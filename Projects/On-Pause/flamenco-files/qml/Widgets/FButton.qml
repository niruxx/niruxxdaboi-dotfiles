import QtQuick
import QtQuick.Layouts
import Flamenco.Files

// variant: filled | tonal | outlined | text | danger
Rectangle {
    id: root

    property string text
    property string icon
    property string variant: "filled"
    property bool disabled: false
    readonly property color fg: variant === "filled" ? Theme.textOnAccent : variant === "danger" ? Theme.bg : variant === "tonal" ? Theme.text : Theme.accent

    signal clicked

    implicitHeight: 40
    implicitWidth: row.implicitWidth + 36
    // M3 expressive: pressed buttons morph from pill to rounded square
    radius: sl.pressed ? Theme.rSm : height / 2
    color: variant === "filled" ? Theme.accent : variant === "danger" ? Theme.error : variant === "tonal" ? Theme.surfaceHighest : "transparent"
    border.width: variant === "outlined" ? 1 : 0
    border.color: Theme.border
    opacity: disabled ? 0.45 : 1
    activeFocusOnTab: !disabled

    Behavior on radius { Anim { duration: Theme.durShort } }
    Behavior on color { CAnim {} }

    Keys.onReturnPressed: if (!disabled) root.clicked()
    Keys.onSpacePressed: if (!disabled) root.clicked()

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        FIcon {
            visible: root.icon !== ""
            icon: root.icon
            size: 18
            color: root.fg
        }
        FText {
            text: root.text
            color: root.fg
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: parent.radius + 3
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
        visible: root.activeFocus
    }

    StateLayer {
        id: sl
        disabled: root.disabled
        tint: root.fg
        onClicked: root.clicked()
    }
}
