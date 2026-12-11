import QtQuick
import Flamenco.Edit

// M3 switch: the handle grows when on (and more while pressed) and shows a check.
Rectangle {
    id: root

    property bool checked: false
    property bool disabled: false
    signal toggled

    implicitWidth: 52
    implicitHeight: 32
    radius: height / 2
    color: checked ? Theme.accent : Theme.surfaceHighest
    border.width: checked ? 0 : 2
    border.color: Theme.border
    opacity: disabled ? 0.4 : 1
    activeFocusOnTab: !disabled

    Behavior on color { CAnim { duration: Theme.durShort } }

    Keys.onSpacePressed: if (!disabled) root.toggled()

    Rectangle {
        id: handle
        property real size: sl.pressed ? 28 : root.checked ? 24 : 16
        width: size
        height: size
        radius: size / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - (root.height - size) / 2 : (root.height - size) / 2
        color: root.checked ? Theme.textOnAccent : Theme.textDim

        Behavior on x { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
        Behavior on size { Anim { duration: Theme.durMed; easing.bezierCurve: Theme.curves.springFast } }
        Behavior on color { CAnim { duration: Theme.durShort } }

        FIcon {
            anchors.centerIn: parent
            icon: "check"
            size: 16
            weight: 700
            color: Theme.accent
            opacity: root.checked ? 1 : 0
            Behavior on opacity { Anim { duration: Theme.durShort } }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
        visible: root.activeFocus
    }

    StateLayer {
        id: sl
        disabled: root.disabled
        tint: Theme.text
        onClicked: root.toggled()
    }
}
