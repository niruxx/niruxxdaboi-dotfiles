import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Breadcrumbs as chips (drop files onto one to move them there). Click the empty
// end, or press Ctrl+L, to type a path instead.
Rectangle {
    id: root

    required property var browser
    property bool editing: false

    readonly property string path: browser.path
    readonly property var crumbs: {
        const home = Ops.homePath;
        const trash = Ops.trashPath;
        const out = [];
        let rest;
        if (path === trash || path.startsWith(trash + "/")) {
            out.push({ label: qsTr("Trash"), path: trash, icon: "delete" });
            rest = path.slice(trash.length);
        } else if (path === home || path.startsWith(home + "/")) {
            out.push({ label: qsTr("Home"), path: home, icon: "home" });
            rest = path.slice(home.length);
        } else {
            out.push({ label: "", path: "/", icon: "hard_drive" });
            rest = path;
        }
        let acc = out[0].path === "/" ? "" : out[0].path;
        for (const part of rest.split("/")) {
            if (!part)
                continue;
            acc += "/" + part;
            out.push({ label: part, path: acc, icon: "" });
        }
        return out;
    }

    function edit() {
        editing = true;
        field.text = path;
        field.focusInput();
        field.input.selectAll();
    }

    function commit() {
        const target = Ops.normalize(field.text, root.path);
        if (Ops.isDir(target)) {
            browser.navigate(target);
            editing = false;
            browser.focusView();
        } else if (Ops.exists(target)) {
            // a file: show it in its folder
            browser.navigate(Ops.parentOf(target), target);
            editing = false;
            browser.focusView();
        } else {
            browser.app.toast(qsTr("“%1” doesn't exist").arg(field.text), "", true);
        }
    }

    implicitHeight: 40
    radius: height / 2
    color: Theme.surfaceHigh
    border.width: editing ? 2 : 0
    border.color: Theme.accent
    clip: true

    Behavior on border.width { Anim { duration: Theme.durShort } }

    // the empty end of the bar (behind the crumbs): click to type a path
    MouseArea {
        visible: !root.editing
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onClicked: root.edit()
    }

    // ── crumbs ──
    ListView {
        id: crumbList
        visible: !root.editing
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        orientation: ListView.Horizontal
        spacing: 0
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        model: root.crumbs
        // keep the end (the current folder) in view
        onCountChanged: Qt.callLater(() => positionViewAtEnd())
        onWidthChanged: Qt.callLater(() => positionViewAtEnd())

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durMed }
                NumberAnimation { property: "scale"; from: 0.7; to: 1; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
            }
        }

        delegate: Row {
            id: crumb
            required property var modelData
            required property int index
            readonly property bool last: index === crumbList.count - 1
            height: crumbList.height
            spacing: 0

            FIcon {
                visible: crumb.index > 0
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron_right"
                size: 18
                color: Theme.textDim
            }

            Rectangle {
                id: chip
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: chipRow.implicitWidth + 20
                radius: crumbMouse.pressed ? Theme.rSm : height / 2
                color: drop.containsDrag ? Theme.alpha(Theme.accent, 0.3) : crumb.last ? Theme.accent : "transparent"
                Behavior on color { CAnim { duration: Theme.durShort } }
                Behavior on radius { Anim { duration: Theme.durShort } }

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    FIcon {
                        visible: crumb.modelData.icon !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        icon: crumb.modelData.icon
                        size: 18
                        fill: crumb.last ? 1 : 0
                        color: crumb.last ? Theme.textOnAccent : Theme.text
                    }
                    FText {
                        visible: crumb.modelData.label !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: crumb.modelData.label
                        font.weight: crumb.last ? Font.DemiBold : Font.Medium
                        color: crumb.last ? Theme.textOnAccent : Theme.text
                    }
                }

                StateLayer {
                    id: crumbMouse
                    tint: crumb.last ? Theme.textOnAccent : Theme.text
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton)
                            root.browser.app.newTab(crumb.modelData.path, false);
                        else if (mouse.button === Qt.RightButton)
                            root.browser.app.showFolderMenu(root.browser, crumb.modelData.path);
                        else
                            root.browser.navigate(crumb.modelData.path);
                    }
                }
                DropArea {
                    id: drop
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onEntered: d => d.accept(d.proposedAction)
                    onDropped: d => root.browser.handleDrop(d, crumb.modelData.path)
                }
            }
        }
    }

    // fade the start of the trail when it's scrolled out of view
    Rectangle {
        visible: !root.editing && crumbList.contentX > 1
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 64
        radius: root.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.55; color: root.color }
            GradientStop { position: 1; color: Theme.alpha(root.color, 0) }
        }
        FIcon {
            anchors.verticalCenter: parent.verticalCenter
            x: 12
            icon: "more_horiz"
            size: 18
            color: Theme.textDim
        }
    }

    // ── typing a path ──
    FTextField {
        id: field
        visible: root.editing
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 0
        icon: "folder_open"
        placeholder: qsTr("Type a path, like ~/Documents")
        onAccepted: root.commit()
        input.onActiveFocusChanged: if (!input.activeFocus) root.editing = false
        onKeyPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.editing = false;
                root.browser.focusView();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                // complete the folder name
                const t = Ops.normalize(field.text, root.path);
                const done = root.browser.app.completePath(t);
                if (done)
                    field.text = done;
                event.accepted = true;
            }
        }
    }
}
