import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Files

// M3 dialog: hero icon, headline, body, actions at the bottom right.
Popup {
    id: root

    property string title: ""
    property string icon: ""
    property color iconColor: Theme.accent
    property string message: ""
    default property alias body: bodyColumn.data
    property alias actions: actionRow.data

    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    width: Math.min(parent ? parent.width - 48 : 420, 440)
    padding: 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Overlay.modal: Rectangle {
        color: Theme.alpha(Theme.shadow, 0.42)
        Behavior on opacity { Anim {} }
    }

    background: Item {
        Shadow {
            anchors.fill: parent
            radius: Theme.rXl
            blur: 1
            offsetY: 8
            strength: 0.5
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.rXl
            color: Theme.surfaceHigh
        }
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durShort }
            NumberAnimation { property: "scale"; from: 0.88; to: 1; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durShort }
            NumberAnimation { property: "scale"; from: 1; to: 0.95; duration: Theme.durShort }
        }
    }

    contentItem: ColumnLayout {
        spacing: 16

        Rectangle {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 56
            implicitHeight: 56
            radius: Theme.rLg
            color: Theme.alpha(root.iconColor, 0.16)
            FIcon {
                anchors.centerIn: parent
                icon: root.icon
                size: 28
                color: root.iconColor
                fill: 1
            }
        }

        FText {
            visible: root.title !== ""
            Layout.fillWidth: true
            text: root.title
            font.pixelSize: Theme.fsXl + 2
            font.weight: Font.Bold
            horizontalAlignment: root.icon !== "" ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: Text.Wrap
        }

        FText {
            visible: root.message !== ""
            Layout.fillWidth: true
            text: root.message
            dim: true
            wrapMode: Text.Wrap
            horizontalAlignment: root.icon !== "" ? Text.AlignHCenter : Text.AlignLeft
            lineHeight: 1.15
        }

        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            spacing: 12
        }

        RowLayout {
            id: actionRow
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 8
            spacing: 8
        }
    }
}
