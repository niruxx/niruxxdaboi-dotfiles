import QtQuick
import QtQuick.Window

// Without a system title bar the app resizes itself: thin grips on every edge
// and corner hand the drag to the compositor (startSystemResize).
Item {
    id: root

    required property Window window
    property int grip: 6
    readonly property bool active: window.visibility === Window.Windowed

    anchors.fill: parent
    visible: active
    z: 1000

    component Grip: MouseArea {
        property int edges
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: {
            const h = edges & (Qt.LeftEdge | Qt.RightEdge);
            const v = edges & (Qt.TopEdge | Qt.BottomEdge);
            if (h && v)
                return (edges === (Qt.LeftEdge | Qt.TopEdge) || edges === (Qt.RightEdge | Qt.BottomEdge)) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
            return h ? Qt.SizeHorCursor : Qt.SizeVerCursor;
        }
        onPressed: root.window.startSystemResize(edges)
    }

    Grip { edges: Qt.TopEdge; x: root.grip * 2; width: parent.width - root.grip * 4; height: root.grip }
    Grip { edges: Qt.BottomEdge; x: root.grip * 2; y: parent.height - root.grip; width: parent.width - root.grip * 4; height: root.grip }
    Grip { edges: Qt.LeftEdge; y: root.grip * 2; width: root.grip; height: parent.height - root.grip * 4 }
    Grip { edges: Qt.RightEdge; x: parent.width - root.grip; y: root.grip * 2; width: root.grip; height: parent.height - root.grip * 4 }
    Grip { edges: Qt.TopEdge | Qt.LeftEdge; width: root.grip * 2; height: root.grip * 2 }
    Grip { edges: Qt.TopEdge | Qt.RightEdge; x: parent.width - width; width: root.grip * 2; height: root.grip * 2 }
    Grip { edges: Qt.BottomEdge | Qt.LeftEdge; y: parent.height - height; width: root.grip * 2; height: root.grip * 2 }
    Grip { edges: Qt.BottomEdge | Qt.RightEdge; x: parent.width - width; y: parent.height - height; width: root.grip * 2; height: root.grip * 2 }
}
