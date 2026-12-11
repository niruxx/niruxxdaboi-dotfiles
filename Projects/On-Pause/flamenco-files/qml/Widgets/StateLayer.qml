import QtQuick
import QtQuick.Effects
import Flamenco.Files

// Hover / press overlay with an expanding ripple, clipped to the parent's radius.
// Place it as the last child of a Rectangle-like control.
MouseArea {
    id: root

    property real radius: parent?.radius ?? 0
    property color tint: Theme.text
    property bool disabled: false

    anchors.fill: parent
    hoverEnabled: true
    enabled: !disabled
    cursorShape: disabled ? Qt.ArrowCursor : Qt.PointingHandCursor

    onPressed: event => {
        if (Theme.ripple)
            ripple.burst(event.x, event.y);
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        opacity: root.disabled ? 0 : root.pressed ? 0.14 : root.containsMouse ? 0.08 : 0

        Behavior on opacity { Anim { duration: Theme.durShort } }
    }

    // the ripple, masked to the rounded shape only while it plays
    Item {
        id: rippleBox
        anchors.fill: parent
        visible: anim.running
        layer.enabled: anim.running
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Rectangle {
            id: ripple

            property real cx: 0
            property real cy: 0

            function burst(px, py) {
                cx = px;
                cy = py;
                anim.restart();
            }

            x: cx - width / 2
            y: cy - height / 2
            width: 0
            height: width
            radius: width / 2
            color: root.tint
            opacity: 0

            ParallelAnimation {
                id: anim

                NumberAnimation {
                    target: ripple
                    property: "width"
                    from: 0
                    to: Math.hypot(root.width, root.height) * 2.2
                    duration: Theme.durXl
                    easing.type: Easing.OutCubic
                }
                SequentialAnimation {
                    NumberAnimation { target: ripple; property: "opacity"; to: 0.16; duration: 70 }
                    NumberAnimation { target: ripple; property: "opacity"; to: 0; duration: Theme.durXl; easing.type: Easing.InQuad }
                }
            }
        }
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
}
