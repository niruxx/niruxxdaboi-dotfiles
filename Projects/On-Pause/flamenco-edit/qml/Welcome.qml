import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// No documents open: a hero shape, the two ways to start, and recent files.
Item {
    id: root

    required property var app

    // drop files anywhere to open them
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            for (const u of d.urls)
                root.app.openFile(App.toLocalPath(u), true);
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 460)
        spacing: 0

        // M3 expressive hero: a soft "cookie" that slowly turns, the badge on top
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 112
            implicitHeight: 112

            Rectangle {
                anchors.centerIn: parent
                width: 104
                height: 104
                radius: Theme.rXl + 8
                color: Theme.accentContainer
                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 24000
                    loops: Animation.Infinite
                    running: root.visible && Theme.speed > 0 && Theme.motion !== "minimal"
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 104
                height: 104
                radius: Theme.rXl + 8
                rotation: 45
                color: Theme.alpha(Theme.accent, 0.12)
            }
            FIcon {
                anchors.centerIn: parent
                icon: "edit_note"
                size: 48
                fill: 1
                color: Theme.textOnContainer
            }
        }

        FText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 24
            text: qsTr("Start writing")
            font.pixelSize: Theme.fsXxl
            font.weight: Font.Bold
        }
        FText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            text: qsTr("Make a new document, open a file, or drop one here.")
            dim: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 22
            spacing: 10
            FButton {
                text: qsTr("New document")
                icon: "note_add"
                onClicked: root.app.newDocument()
            }
            FButton {
                text: qsTr("Open…")
                icon: "file_open"
                variant: "tonal"
                onClicked: root.app.openDialog()
            }
        }

        // ── recent ──
        RowLayout {
            visible: App.recent.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 32
            Layout.bottomMargin: 6
            FText {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                text: qsTr("Recent")
                font.pixelSize: Theme.fsSm
                font.weight: Font.Bold
                color: Theme.accent
            }
            FButton {
                text: qsTr("Clear")
                variant: "text"
                implicitHeight: 30
                onClicked: App.clearRecent()
            }
        }

        Rectangle {
            visible: App.recent.length > 0
            Layout.fillWidth: true
            implicitHeight: recentList.implicitHeight + 8
            radius: Theme.rLg
            color: Theme.surfaceHigh

            Column {
                id: recentList
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 4
                spacing: 2

                Repeater {
                    model: App.recent.slice(0, 6)
                    Rectangle {
                        id: item
                        required property string modelData
                        required property int index
                        readonly property string kind: App.kindOf(modelData)
                        readonly property bool gone: !App.exists(modelData)
                        width: recentList.width
                        height: 52
                        radius: Theme.rMd
                        color: "transparent"
                        opacity: gone ? 0.5 : 1

                        // stagger in
                        property real shift: 12
                        transform: Translate { y: item.shift }
                        Component.onCompleted: shift = 0
                        Behavior on shift { SequentialAnimation { PauseAnimation { duration: item.index * 40 } Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.emphasizedDecel } } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 6
                            spacing: 12
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Theme.rSm
                                color: Theme.alpha(Theme.kindColor(item.kind), 0.16)
                                FIcon {
                                    anchors.centerIn: parent
                                    icon: Theme.kindIcon(item.kind)
                                    size: 18
                                    fill: 1
                                    color: Theme.kindColor(item.kind)
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                FText {
                                    Layout.fillWidth: true
                                    text: App.fileName(item.modelData)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideMiddle
                                }
                                FText {
                                    Layout.fillWidth: true
                                    text: item.gone ? qsTr("Not found") : App.prettyPath(App.parentOf(item.modelData))
                                    dim: true
                                    font.pixelSize: Theme.fsXs
                                    elide: Text.ElideMiddle
                                }
                            }
                        }
                        StateLayer {
                            id: rsl
                            onClicked: item.gone ? App.removeRecent(item.modelData) : root.app.openFile(item.modelData, true)
                        }
                        FIconButton {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: rsl.containsMouse || hovered
                            icon: "close"
                            size: 28
                            iconColor: Theme.textDim
                            tooltip: qsTr("Remove from recent")
                            onClicked: App.removeRecent(item.modelData)
                        }
                    }
                }
            }
        }
    }
}
