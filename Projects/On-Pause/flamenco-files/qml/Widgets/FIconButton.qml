import QtQuick
import QtQuick.Controls.Basic
import Flamenco.Files

Rectangle {
    id: root

    property string icon
    property int size: 36
    property int iconSize: Math.round(size * 0.56)
    property bool active: false
    property bool flat: true
    property bool disabled: false
    property string tooltip: ""
    property color activeColor: Theme.accent
    property color iconColor: active ? Theme.textOnAccent : Theme.text
    readonly property bool hovered: sl.containsMouse

    signal clicked
    signal rightClicked
    signal middleClicked

    implicitWidth: size
    implicitHeight: size
    radius: active ? Math.min(Theme.rMd, size / 2) : size / 2
    color: active ? activeColor : flat ? "transparent" : Theme.surfaceHigh
    opacity: disabled ? 0.38 : 1
    scale: sl.pressed ? 0.88 : 1

    Behavior on color { CAnim {} }
    Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }
    Behavior on scale { Anim { duration: Theme.durShort; easing.bezierCurve: Theme.curves.springFast } }

    FIcon {
        anchors.centerIn: parent
        icon: root.icon
        size: root.iconSize
        color: root.iconColor
        fill: root.active || root.hovered ? 1 : 0
    }

    StateLayer {
        id: sl
        disabled: root.disabled
        tint: root.iconColor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.rightClicked();
            else if (mouse.button === Qt.MiddleButton)
                root.middleClicked();
            else
                root.clicked();
        }
    }

    ToolTip {
        id: tip
        visible: root.tooltip !== "" && sl.containsMouse && !sl.pressed
        delay: 600
        text: root.tooltip
        y: root.height + 6
        padding: 0
        contentItem: FText {
            text: tip.text
            color: Theme.inverseText
            font.pixelSize: Theme.fsSm
            leftPadding: 10
            rightPadding: 10
            topPadding: 6
            bottomPadding: 6
        }
        background: Rectangle {
            radius: Theme.rXs
            color: Theme.inverseSurface
        }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durShort } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durShort } }
    }
}
