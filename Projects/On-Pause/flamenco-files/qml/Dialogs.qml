import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Reusable dialogs: ask for a name, confirm something, pick an app.
Item {
    id: root

    readonly property bool anyOpen: promptDialog.visible || confirmDialog.visible || appDialog.visible

    // ── name prompt ──
    // opts: { title, icon, text, confirm, selectBase, accept: name => "" | error }
    function prompt(opts) {
        promptDialog.opts = opts;
        promptDialog.title = opts.title;
        promptDialog.icon = opts.icon ?? "edit";
        promptDialog.error = "";
        promptField.text = opts.text ?? "";
        promptDialog.open();
    }

    // opts: { title, message, icon, confirm, danger, accept: () => {} }
    function confirm(opts) {
        confirmDialog.opts = opts;
        confirmDialog.title = opts.title;
        confirmDialog.message = opts.message ?? "";
        confirmDialog.icon = opts.icon ?? "help";
        confirmDialog.iconColor = opts.danger ? Theme.error : Theme.accent;
        confirmDialog.open();
    }

    // every installed app, to open `paths` with; can also become the default for `mime`
    function chooseApp(paths, mime, typeName) {
        appDialog.paths = paths;
        appDialog.mime = mime;
        appDialog.typeName = typeName;
        appDialog.apps = Apps.allApps();
        appSearch.text = "";
        appDialog.selected = "";
        makeDefault.checked = false;
        appDialog.open();
    }

    FDialog {
        id: promptDialog
        property var opts: ({})
        property string error: ""

        function submit() {
            const err = opts.accept(promptField.text);
            if (err) {
                error = err;
                shake.restart();
            } else {
                close();
            }
        }

        onOpened: {
            promptField.focusInput();
            // rename: select the name, not the extension
            const t = promptField.text;
            const dot = t.lastIndexOf(".");
            if (opts.selectBase && dot > 0)
                promptField.input.select(0, t.match(/\.tar\.[^.]+$/) ? t.lastIndexOf(".tar.") : dot);
            else
                promptField.input.selectAll();
        }

        FTextField {
            id: promptField
            Layout.fillWidth: true
            border.color: promptDialog.error ? Theme.error : input.activeFocus ? Theme.accent : Theme.border
            onAccepted: promptDialog.submit()
            onEdited: promptDialog.error = ""
            transform: Translate { id: shakeT }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeT; property: "x"; to: 8; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: -8; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: 4; duration: 60 }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 60 }
            }
        }
        FText {
            visible: promptDialog.error !== ""
            Layout.fillWidth: true
            text: promptDialog.error
            color: Theme.error
            font.pixelSize: Theme.fsSm
            wrapMode: Text.Wrap
        }

        actions: [
            FButton {
                text: qsTr("Cancel")
                variant: "text"
                onClicked: promptDialog.close()
            },
            FButton {
                text: promptDialog.opts.confirm ?? qsTr("OK")
                disabled: promptField.text.trim() === ""
                onClicked: promptDialog.submit()
            }
        ]
    }

    FDialog {
        id: confirmDialog
        property var opts: ({})

        onOpened: confirmButton.forceActiveFocus()

        actions: [
            FButton {
                text: qsTr("Cancel")
                variant: "text"
                onClicked: confirmDialog.close()
            },
            FButton {
                id: confirmButton
                text: confirmDialog.opts.confirm ?? qsTr("OK")
                variant: confirmDialog.opts.danger ? "danger" : "filled"
                onClicked: {
                    confirmDialog.close();
                    confirmDialog.opts.accept();
                }
            }
        ]
    }

    FDialog {
        id: appDialog
        property var paths: []
        property string mime: ""
        property string typeName: ""
        property var apps: []
        property string selected: ""

        title: qsTr("Open with…")
        icon: "apps"
        width: Math.min(parent ? parent.width - 48 : 480, 480)

        onOpened: appSearch.focusInput()

        function launch() {
            if (!selected)
                return;
            if (makeDefault.checked)
                Apps.setDefault(selected, mime);
            Apps.launch(selected, paths);
            close();
        }

        FTextField {
            id: appSearch
            Layout.fillWidth: true
            icon: "search"
            placeholder: qsTr("Search apps")
            clearable: true
            onAccepted: {
                if (appList.count > 0) {
                    appDialog.selected = appList.itemAtIndex(0)?.modelData.id ?? "";
                    appDialog.launch();
                }
            }
        }

        ListView {
            id: appList
            Layout.fillWidth: true
            Layout.preferredHeight: 300
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            FScrollBar.vertical: FScrollBar {}
            model: appDialog.apps.filter(a => a.name.toLowerCase().includes(appSearch.text.toLowerCase()))

            delegate: Rectangle {
                id: appRow
                required property var modelData
                readonly property bool chosen: appDialog.selected === modelData.id
                width: appList.width - 8
                height: 48
                radius: chosen ? Theme.rMd : height / 2
                color: chosen ? Theme.accentContainer : "transparent"
                Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12
                    AppIcon {
                        name: appRow.modelData.icon || "application-x-executable"
                        size: 28
                    }
                    FText {
                        Layout.fillWidth: true
                        text: appRow.modelData.name
                        elide: Text.ElideRight
                        font.weight: appRow.chosen ? Font.DemiBold : Font.Normal
                        color: appRow.chosen ? Theme.textOnAccentContainer : Theme.text
                    }
                }
                StateLayer {
                    onClicked: appDialog.selected = appRow.modelData.id
                    onDoubleClicked: {
                        appDialog.selected = appRow.modelData.id;
                        appDialog.launch();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            CheckBox {
                id: makeDefault
                padding: 0
                indicator: Rectangle {
                    implicitWidth: 20
                    implicitHeight: 20
                    radius: 6
                    color: makeDefault.checked ? Theme.accent : "transparent"
                    border.width: makeDefault.checked ? 0 : 2
                    border.color: Theme.textDim
                    FIcon {
                        anchors.centerIn: parent
                        visible: makeDefault.checked
                        icon: "check"
                        size: 16
                        weight: 700
                        color: Theme.textOnAccent
                    }
                }
                contentItem: FText {
                    leftPadding: 30
                    text: qsTr("Always open %1 with it").arg(appDialog.typeName || qsTr("this type"))
                    wrapMode: Text.Wrap
                }
            }
        }

        actions: [
            FButton {
                text: qsTr("Cancel")
                variant: "text"
                onClicked: appDialog.close()
            },
            FButton {
                text: qsTr("Open")
                disabled: appDialog.selected === ""
                onClicked: appDialog.launch()
            }
        ]
    }
}
