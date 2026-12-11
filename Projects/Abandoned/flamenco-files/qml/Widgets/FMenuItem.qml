import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Files

MenuItem {
    id: root

    property string glyph: ""
    property string appIcon: ""     // an app's icon name, instead of a glyph
    property string hint: ""
    property bool danger: false
    readonly property color fg: danger ? Theme.error : Theme.text

    height: visible ? implicitHeight : 0
    implicitHeight: 40
    implicitWidth: row.implicitWidth + leftPadding + rightPadding
    leftPadding: 12
    rightPadding: 12
    opacity: enabled ? 1 : 0.4

    arrow: null
    indicator: null

    contentItem: RowLayout {
        id: row
        spacing: 12

        Item {
            implicitWidth: 20
            implicitHeight: 20
            FIcon {
                anchors.centerIn: parent
                visible: root.appIcon === ""
                icon: root.checkable ? (root.checked ? "check" : "") : root.glyph
                size: 20
                color: root.checkable ? Theme.accent : root.danger ? Theme.error : Theme.textDim
                fill: root.highlighted ? 1 : 0
            }
            AppIcon {
                anchors.fill: parent
                visible: root.appIcon !== ""
                name: root.appIcon
                size: 20
            }
        }
        FText {
            Layout.fillWidth: true
            text: root.text
            color: root.fg
            elide: Text.ElideRight
        }
        FText {
            visible: root.hint !== ""
            text: root.hint
            dim: true
            font.pixelSize: Theme.fsSm
        }
        FIcon {
            visible: root.subMenu !== null
            icon: "chevron_right"
            size: 18
            color: Theme.textDim
        }
    }

    background: Rectangle {
        radius: Theme.rSm
        color: root.highlighted ? Theme.alpha(root.danger ? Theme.error : Theme.text, 0.09) : "transparent"
        Behavior on color { CAnim { duration: Theme.durShort } }
    }
}
