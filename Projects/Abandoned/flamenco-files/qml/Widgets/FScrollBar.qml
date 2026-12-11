import QtQuick
import QtQuick.Controls.Basic
import Flamenco.Files

// Thin pill that widens under the pointer, like the shell's FScroll.
ScrollBar {
    id: root

    padding: 3
    minimumSize: 0.06
    policy: size < 1 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

    contentItem: Rectangle {
        implicitWidth: root.hovered || root.pressed ? 8 : 4
        implicitHeight: implicitWidth
        radius: width / 2
        color: root.pressed ? Theme.accent : Theme.textDim
        opacity: root.pressed || root.hovered ? 0.9 : root.active ? 0.55 : 0.3

        Behavior on implicitWidth { Anim { duration: Theme.durShort } }
        Behavior on opacity { Anim {} }
        Behavior on color { CAnim {} }
    }

    background: Rectangle {
        implicitWidth: 14
        radius: width / 2
        color: Theme.alpha(Theme.text, 0.06)
        opacity: root.hovered || root.pressed ? 1 : 0
        Behavior on opacity { Anim {} }
    }
}
