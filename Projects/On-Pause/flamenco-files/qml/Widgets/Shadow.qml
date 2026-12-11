import QtQuick
import QtQuick.Effects
import Flamenco.Files

// A soft drop shadow for a rounded surface. Put it behind the surface, never on
// it: where shader effects can't run (software rendering, some VMs) only the
// shadow is lost, not the surface itself.
Item {
    id: root

    property real radius: 0
    property real blur: 0.8
    property real offsetY: 4
    property real strength: 0.45

    visible: Theme.shadows

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: root.radius
        color: "black"
        visible: false
        layer.enabled: root.visible
    }
    MultiEffect {
        anchors.fill: shape
        source: shape
        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: Theme.alpha(Theme.shadow, root.strength)
        shadowBlur: root.blur
        shadowVerticalOffset: root.offsetY
        // only the shadow: the surface on top draws the shape itself
        opacity: 1
    }
}
