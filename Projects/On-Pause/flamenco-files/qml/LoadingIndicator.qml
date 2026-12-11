import QtQuick
import Flamenco.Files

// M3 Expressive loading indicator: a shape that turns and morphs between a
// rounded square and a circle, in a tonal container.
Rectangle {
    id: root

    property bool running: visible
    property int size: 48

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: Theme.accentContainer

    Rectangle {
        id: shape
        anchors.centerIn: parent
        width: root.size * 0.5
        height: width
        color: Theme.accent
        radius: width * 0.18
        antialiasing: true

        RotationAnimator on rotation {
            running: root.running
            from: 0
            to: 360
            duration: 1600
            loops: Animation.Infinite
        }
        SequentialAnimation on radius {
            running: root.running
            loops: Animation.Infinite
            NumberAnimation { to: shape.width / 2; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
            NumberAnimation { to: shape.width * 0.18; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        }
        SequentialAnimation on scale {
            running: root.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.78; duration: 520; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
        }
    }
}
