import QtQuick
import Flamenco.Backend
import Flamenco.Files

// What grid cells and list rows share: the selection / hover / drop highlight,
// clicks, dragging files out, and dropping files onto a folder.
Item {
    id: root

    required property var browser
    required property int index
    required property string path
    required property string name
    required property bool isDir
    required property bool selected
    required property string mimeType

    property real radius: Theme.rMd
    readonly property bool hovered: mouse.containsMouse
    readonly property bool current: browser.currentIndex === index && browser.keyboardActive
    readonly property bool dropTarget: dropArea.containsDrag

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.radius
        color: root.dropTarget ? Theme.alpha(Theme.accent, 0.24) : root.selected ? Theme.accentContainer : root.hovered ? Theme.alpha(Theme.text, 0.06) : "transparent"
        border.width: root.current || root.dropTarget ? 2 : 0
        border.color: Theme.accent

        Behavior on color { CAnim { duration: Theme.durShort } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onPressed: event => root.browser.itemPressed(root.index, event)
        onReleased: event => {
            if (!drag.active)
                root.browser.itemReleased(root.index, event);
        }
        onDoubleClicked: event => {
            if (event.button === Qt.LeftButton && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                root.browser.activate(root.index);
        }
        onClicked: event => {
            if (event.button === Qt.MiddleButton && root.isDir)
                root.browser.app.newTab(root.path, false);
        }
    }

    // ── dragging out: to other folders, other tabs, the sidebar or other apps ──
    DragHandler {
        id: drag
        target: null
        acceptedButtons: Qt.LeftButton
        dragThreshold: 10
        onActiveChanged: {
            if (active) {
                const paths = root.selected ? root.browser.model.selectedPaths() : [root.path];
                root.Drag.mimeData = {
                    "text/uri-list": paths.map(p => "file://" + p.split("/").map(encodeURIComponent).join("/")).join("\r\n") + "\r\n"
                };
                root.Drag.imageSource = "image://appicon/" + encodeURIComponent(root.isDir ? "folder" : root.mimeType.replace("/", "-"));
                root.browser.dragging = true;
                root.Drag.active = true;
            } else {
                root.Drag.active = false;
                root.browser.dragging = false;
            }
        }
    }
    Drag.dragType: Drag.Automatic
    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
    Drag.proposedAction: Qt.MoveAction
    Drag.hotSpot.x: 24
    Drag.hotSpot.y: 24

    // ── dropping onto a folder ──
    DropArea {
        id: dropArea
        anchors.fill: parent
        enabled: root.isDir && !(root.selected && root.browser.dragging)
        keys: ["text/uri-list"]
        onEntered: drag => drag.accept(drag.proposedAction)
        onDropped: drop => root.browser.handleDrop(drop, root.path)
    }

    // spring-open a folder you hover with a drag
    Timer {
        interval: 900
        running: root.dropTarget
        onTriggered: root.browser.navigate(root.path)
    }
}
