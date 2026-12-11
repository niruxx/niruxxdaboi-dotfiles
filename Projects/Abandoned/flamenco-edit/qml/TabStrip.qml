import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// Tabs as pills, like Flamenco Files. A dot marks unsaved changes and turns into
// the close button under the pointer; middle-click closes.
Item {
    id: root

    required property var app
    readonly property int n: app.tabs.length
    readonly property real tabWidth: Math.max(110, Math.min(220, (width - addButton.width - 8) / Math.max(1, n)))

    implicitHeight: 40
    clip: true

    Flickable {
        id: strip
        anchors.fill: parent
        contentWidth: row.width
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        Row {
            id: row
            height: parent.height
            spacing: 4

            Repeater {
                model: root.app.tabs

                Rectangle {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool active: root.app.current === modelData
                    readonly property bool dirty: modelData.document.modified

                    anchors.verticalCenter: parent.verticalCenter
                    width: root.tabWidth
                    height: 36
                    radius: active ? Theme.rMd : height / 2
                    color: active ? Theme.surface : sl.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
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
                        if (active)
                            strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, x));
                    }
                    onActiveChanged: if (active && (x < strip.contentX || x + width > strip.contentX + strip.width))
                        strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, x - (strip.width - width) / 2))
                    Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
                    Behavior on opacity { Anim { duration: Theme.durShort } }

                    StateLayer {
                        id: sl
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton)
                                root.app.closeTab(tab.index);
                            else if (mouse.button === Qt.RightButton)
                                tabMenu.show(tab.modelData);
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
                            icon: Theme.kindIcon(tab.modelData.kind)
                            size: 18
                            fill: tab.active ? 1 : 0
                            color: tab.active ? Theme.kindColor(tab.modelData.kind) : Theme.textDim
                        }
                        FText {
                            Layout.fillWidth: true
                            text: tab.modelData.title
                            elide: Text.ElideMiddle
                            font.weight: tab.active ? Font.DemiBold : Font.Normal
                            font.italic: tab.modelData.document.untitled
                            color: tab.active ? Theme.text : Theme.textDim
                        }
                        Item {
                            implicitWidth: 26
                            implicitHeight: 26
                            readonly property bool hover: sl.containsMouse || closeBtn.hovered

                            // unsaved: a dot, which becomes × under the pointer
                            Rectangle {
                                anchors.centerIn: parent
                                visible: tab.dirty && !parent.hover
                                width: 9
                                height: 9
                                radius: 4.5
                                color: Theme.accent
                            }
                            FIconButton {
                                id: closeBtn
                                anchors.centerIn: parent
                                visible: parent.hover || (tab.active && !tab.dirty)
                                icon: "close"
                                size: 26
                                iconColor: Theme.textDim
                                onClicked: root.app.closeTab(tab.index)
                            }
                        }
                    }
                }
            }

            FIconButton {
                id: addButton
                anchors.verticalCenter: parent.verticalCenter
                icon: "add"
                size: 34
                tooltip: qsTr("New document (Ctrl+N)")
                onClicked: root.app.newDocument()
            }
        }
    }

    FMenu {
        id: tabMenu
        property var ed: null
        function show(e) {
            ed = e;
            popup();
        }
        FMenuItem { text: qsTr("Close"); glyph: "close"; hint: "Ctrl+W"; onTriggered: root.app.closeTab(root.app.tabs.indexOf(tabMenu.ed)) }
        FMenuItem { text: qsTr("Close others"); glyph: "tab_close"; enabled: root.n > 1; onTriggered: root.app.closeOthers(tabMenu.ed) }
        MenuSeparatorLine {}
        FMenuItem {
            text: qsTr("Copy path")
            glyph: "content_copy"
            enabled: tabMenu.ed !== null && !tabMenu.ed.document.untitled
            onTriggered: App.copyText(tabMenu.ed.document.path)
        }
        FMenuItem {
            text: qsTr("Show in Files")
            glyph: "folder_open"
            enabled: tabMenu.ed !== null && !tabMenu.ed.document.untitled
            onTriggered: App.showInFiles(tabMenu.ed.document.path)
        }
        FMenuItem {
            text: qsTr("Open in new window")
            glyph: "open_in_new"
            enabled: tabMenu.ed !== null && !tabMenu.ed.document.untitled && !tabMenu.ed.document.modified
            onTriggered: {
                const ed = tabMenu.ed;
                App.newWindow([ed.document.path]);
                root.app.closeTab(root.app.tabs.indexOf(ed), true);
            }
        }
    }
}
