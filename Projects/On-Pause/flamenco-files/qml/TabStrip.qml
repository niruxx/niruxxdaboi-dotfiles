import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Tabs as pills. Middle-click closes; drop files onto one to move them into its
// folder (hold the drag there and it opens).
Item {
    id: root

    required property var app
    readonly property int n: app.tabs.length
    readonly property real tabWidth: Math.max(96, Math.min(220, (width - addButton.width - 8) / Math.max(1, n)))

    implicitHeight: 40

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: root.app.tabs

            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool active: root.app.current === modelData
                readonly property bool dropTarget: drop.containsDrag

                width: root.tabWidth
                height: 36
                radius: active ? Theme.rMd : height / 2
                color: dropTarget ? Theme.alpha(Theme.accent, 0.25) : active ? Theme.surface : sl.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                border.width: active ? 1 : 0
                border.color: Theme.alpha(Theme.border, 0.7)

                Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }
                Behavior on color { CAnim { duration: Theme.durShort } }

                // spring in when opened
                scale: 0.6
                opacity: 0
                Component.onCompleted: {
                    scale = 1;
                    opacity = 1;
                }
                Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
                Behavior on opacity { Anim { duration: Theme.durShort } }

                StateLayer {
                    id: sl
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton)
                            root.app.closeTab(tab.index);
                        else
                            root.app.setCurrent(tab.index);
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 4
                    spacing: 8

                    FIcon {
                        icon: tab.modelData.icon
                        size: 18
                        fill: tab.active ? 1 : 0
                        color: tab.active ? Theme.accent : Theme.textDim
                    }
                    FText {
                        Layout.fillWidth: true
                        text: tab.modelData.title
                        elide: Text.ElideMiddle
                        font.weight: tab.active ? Font.DemiBold : Font.Normal
                        color: tab.active ? Theme.text : Theme.textDim
                    }
                    FIconButton {
                        visible: root.n > 1 && (tab.active || sl.containsMouse || hovered)
                        icon: "close"
                        size: 26
                        iconColor: Theme.textDim
                        onClicked: root.app.closeTab(tab.index)
                    }
                }

                DropArea {
                    id: drop
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onEntered: d => d.accept(d.proposedAction)
                    onDropped: d => tab.modelData.handleDrop(d, tab.modelData.path)
                }
                Timer {
                    interval: 700
                    running: tab.dropTarget && !tab.active
                    onTriggered: root.app.setCurrent(tab.index)
                }
            }
        }

        FIconButton {
            id: addButton
            icon: "add"
            size: 34
            tooltip: qsTr("New tab (Ctrl+T)")
            onClicked: root.app.newTab(root.app.current ? root.app.current.path : Ops.homePath, true)
        }
    }
}
