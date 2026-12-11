import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Places, bookmarks and drives, styled like the Flamenco Settings sidebar:
// the current place is an accent pill, sections have accent labels.
Item {
    id: root

    required property var app
    readonly property string current: app.current ? app.current.path : ""

    component Section: FText {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.topMargin: 16
        Layout.bottomMargin: 4
        color: Theme.accent
        font.pixelSize: Theme.fsXs
        font.weight: Font.Bold
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
    }

    component Place: Rectangle {
        id: place

        property string label
        property string path
        property string icon: "folder"
        property string device: ""
        property bool mounted: true
        property bool removable: false
        property real used: 0
        property real total: 0
        property bool bookmark: false
        property bool missing: false
        readonly property bool active: path !== "" && root.current === path
        readonly property bool dropTarget: drop.containsDrag

        signal menu

        Layout.fillWidth: true
        implicitHeight: total > 0 ? 50 : 40
        radius: active ? height / 2 : sl.pressed ? Theme.rSm : height / 2
        color: active ? Theme.accent : dropTarget ? Theme.alpha(Theme.accent, 0.22) : "transparent"
        opacity: missing ? 0.5 : 1
        scale: sl.pressed ? 0.97 : 1

        Behavior on color { CAnim { duration: Theme.durShort } }
        Behavior on scale { Anim { duration: Theme.durShort; easing.bezierCurve: Theme.curves.springFast } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 6
            spacing: 12

            FIcon {
                icon: place.icon
                size: 20
                fill: place.active ? 1 : 0
                color: place.active ? Theme.textOnAccent : place.mounted ? Theme.text : Theme.textDim
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                FText {
                    Layout.fillWidth: true
                    text: place.label
                    elide: Text.ElideRight
                    font.weight: place.active ? Font.DemiBold : Font.Medium
                    color: place.active ? Theme.textOnAccent : place.mounted ? Theme.text : Theme.textDim
                }
                Rectangle {
                    visible: place.total > 0
                    Layout.fillWidth: true
                    Layout.rightMargin: 8
                    implicitHeight: 4
                    radius: 2
                    color: place.active ? Theme.alpha(Theme.textOnAccent, 0.3) : Theme.surfaceHighest
                    Rectangle {
                        readonly property real f: place.total > 0 ? place.used / place.total : 0
                        width: Math.max(4, parent.width * f)
                        height: parent.height
                        radius: 2
                        color: place.active ? Theme.textOnAccent : f > 0.92 ? Theme.error : f > 0.8 ? Theme.warning : Theme.accent
                    }
                }
            }
            FIconButton {
                visible: place.device !== "" && place.mounted && place.removable
                icon: "eject"
                size: 30
                iconColor: place.active ? Theme.textOnAccent : Theme.textDim
                tooltip: qsTr("Eject")
                onClicked: Places.eject(place.device)
            }
        }

        StateLayer {
            id: sl
            tint: place.active ? Theme.textOnAccent : Theme.text
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    place.menu();
                } else if (!place.mounted) {
                    Places.mount(place.device);
                } else if (mouse.button === Qt.MiddleButton) {
                    root.app.newTab(place.path, false);
                } else if (root.app.current) {
                    root.app.current.navigate(place.path);
                    root.app.current.focusView();
                }
            }
        }

        DropArea {
            id: drop
            anchors.fill: parent
            enabled: place.mounted && place.path !== ""
            keys: ["text/uri-list"]
            onEntered: d => d.accept(d.proposedAction)
            onDropped: d => root.app.current?.handleDrop(d, place.path)
        }
    }

    Connections {
        target: Places
        function onMounted(mountPoint) {
            root.app.current?.navigate(mountPoint);
        }
        function onFailed(message) {
            root.app.toast(message, "", true);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // M3 expressive extended FAB
        Rectangle {
            id: fab
            Layout.leftMargin: 12
            Layout.topMargin: 0
            Layout.bottomMargin: 4
            implicitHeight: 52
            implicitWidth: fabRow.implicitWidth + 40
            radius: fabMouse.pressed ? Theme.rMd : Theme.rLg
            color: Theme.accentContainer
            enabled: root.app.current?.model.writable ?? false
            opacity: enabled ? 1 : 0.45
            Behavior on radius { Anim { duration: Theme.durShort } }

            RowLayout {
                id: fabRow
                anchors.centerIn: parent
                spacing: 10
                FIcon {
                    icon: "add"
                    size: 22
                    weight: 600
                    color: Theme.textOnAccentContainer
                }
                FText {
                    text: qsTr("New")
                    font.weight: Font.Bold
                    color: Theme.textOnAccentContainer
                }
            }
            StateLayer {
                id: fabMouse
                tint: Theme.textOnAccentContainer
                onClicked: root.app.showNewMenu(fab)
            }
        }

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: col.implicitHeight + 8
            clip: true
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
            FScrollBar.vertical: FScrollBar {}
            SmoothWheel { view: flick }

            ColumnLayout {
                id: col
                width: flick.width - 16
                x: 8
                spacing: 2

                Section { text: qsTr("Places") }
                Repeater {
                    model: Places.standard
                    Place {
                        required property var modelData
                        label: modelData.name
                        path: modelData.path
                        icon: modelData.icon
                        onMenu: root.app.showFolderMenu(root.app.current, path)
                    }
                }

                Section {
                    text: qsTr("Bookmarks")
                    visible: Places.bookmarks.length > 0
                }
                Repeater {
                    model: Places.bookmarks
                    Place {
                        required property var modelData
                        label: modelData.name
                        path: modelData.path
                        icon: modelData.icon === "folder" ? "bookmark" : modelData.icon
                        bookmark: true
                        missing: !modelData.exists
                        onMenu: root.app.showFolderMenu(root.app.current, path)
                    }
                }

                Section { text: qsTr("Drives") }
                Repeater {
                    model: Places.drives
                    Place {
                        required property var modelData
                        label: modelData.name
                        path: modelData.path
                        icon: modelData.icon
                        device: modelData.device
                        mounted: modelData.mounted
                        removable: modelData.removable
                        used: modelData.used ?? 0
                        total: modelData.total ?? 0
                        onMenu: root.app.showDriveMenu(modelData)
                    }
                }

                Item { implicitHeight: 8 }
                Place {
                    label: qsTr("Trash")
                    path: Ops.trashPath
                    icon: Ops.trashEmpty ? "delete" : "delete_sweep"
                    onMenu: root.app.showTrashMenu()
                }
            }
        }

        // shell integration: dark / light for the whole desktop
        RowLayout {
            visible: Shell.shellInstalled
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 8

            FSegmented {
                Layout.fillWidth: true
                implicitHeight: 36
                options: [{ value: "dark", icon: "dark_mode" }, { value: "light", icon: "light_mode" }]
                current: Shell.dark ? "dark" : "light"
                onSelected: v => Shell.setShellMode(v)
            }
            FIconButton {
                icon: "palette"
                tooltip: qsTr("Shell appearance")
                onClicked: Shell.openShellSettings("appearance")
            }
        }
    }
}
