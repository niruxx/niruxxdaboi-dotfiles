import QtQuick
import QtQuick.Layouts
import Flamenco.Files

// Snackbar: a short message at the bottom, with an optional action.
Item {
    id: root

    property string message: ""
    property string action: ""
    property bool error: false
    property bool shown: false
    signal actionClicked

    function show(msg, act, isError) {
        message = msg;
        action = act ?? "";
        error = !!isError;
        shown = true;
        hideTimer.interval = isError ? 7000 : action !== "" ? 6000 : 3200;
        hideTimer.restart();
    }

    implicitWidth: Math.min(560, card.implicitWidth)
    implicitHeight: card.implicitHeight
    visible: card.opacity > 0

    Timer {
        id: hideTimer
        onTriggered: root.shown = false
    }

    Shadow {
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        scale: card.scale
        opacity: card.opacity
        radius: Theme.rMd
        blur: 0.7
        offsetY: 3
        strength: 0.4
    }

    Rectangle {
        id: card
        width: parent.width
        implicitWidth: row.implicitWidth + 32
        implicitHeight: Math.max(48, row.implicitHeight + 20)
        radius: Theme.rMd
        color: root.error ? Theme.error : Theme.inverseSurface
        opacity: root.shown ? 1 : 0
        y: root.shown ? 0 : 24
        scale: root.shown ? 1 : 0.94

        Behavior on opacity { Anim { duration: Theme.durMed } }
        Behavior on y { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
        Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }

        HoverHandler {
            onHoveredChanged: hovered ? hideTimer.stop() : hideTimer.restart()
        }

        RowLayout {
            id: row
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            spacing: 12

            FIcon {
                visible: root.error
                icon: "error"
                color: Theme.bg
                fill: 1
            }
            FText {
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                text: root.message
                color: Theme.inverseText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            FButton {
                visible: root.action !== ""
                text: root.action
                variant: "text"
                implicitHeight: 36
                onClicked: {
                    root.shown = false;
                    root.actionClicked();
                }
            }
            FIconButton {
                icon: "close"
                size: 32
                iconColor: Theme.inverseText
                onClicked: root.shown = false
            }
        }
    }
}
