import QtQuick
import Flamenco.Files

// An app's icon from the desktop's icon theme (KDE, GNOME…), or a Material
// symbol when the theme doesn't have it.
Item {
    id: root

    property string name: ""
    property int size: 24

    implicitWidth: size
    implicitHeight: size

    Image {
        id: img
        anchors.fill: parent
        source: root.name ? "image://appicon/" + encodeURIComponent(root.name) : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        asynchronous: true
        smooth: true
        visible: status === Image.Ready
    }
    FIcon {
        anchors.centerIn: parent
        visible: img.status !== Image.Ready
        icon: "apps"
        size: Math.round(root.size * 0.85)
        fill: 1
        color: Theme.textDim
    }
}
