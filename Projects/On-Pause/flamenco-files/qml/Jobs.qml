import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Copies, moves and other background work, in a card that rises from the corner.
Rectangle {
    id: root

    readonly property bool shown: Ops.jobs.length > 0

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 24
    radius: Theme.rLg
    color: Theme.surfaceHigh
    border.width: 1
    border.color: Theme.alpha(Theme.border, 0.6)
    visible: opacity > 0
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    transformOrigin: Item.BottomRight

    Behavior on opacity { Anim { duration: Theme.durMed } }
    Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
    Behavior on implicitHeight { Anim { duration: Theme.durMed; easing.bezierCurve: Theme.curves.emphasizedDecel } }

    Shadow {
        anchors.fill: parent
        z: -1
        radius: parent.radius
        strength: 0.4
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10

        Repeater {
            model: Ops.jobs

            RowLayout {
                id: job
                required property var modelData
                readonly property bool failed: modelData.error !== ""
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: Theme.rMd
                    color: job.failed ? Theme.alpha(Theme.error, 0.16) : Theme.accentContainer
                    FIcon {
                        anchors.centerIn: parent
                        icon: job.failed ? "error" : job.modelData.done ? "check" : job.modelData.icon
                        fill: 1
                        color: job.failed ? Theme.error : Theme.textOnAccentContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    FText {
                        Layout.fillWidth: true
                        text: job.modelData.title
                        font.weight: Font.DemiBold
                        elide: Text.ElideMiddle
                    }
                    FText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: job.failed ? job.modelData.error : job.modelData.detail
                        color: job.failed ? Theme.error : Theme.textDim
                        font.pixelSize: Theme.fsSm
                        wrapMode: job.failed ? Text.Wrap : Text.NoWrap
                        elide: Text.ElideMiddle
                        font.features: ({ "tnum": 1 })
                    }

                    // progress (indeterminate: a segment that slides along)
                    Item {
                        visible: !job.modelData.done
                        Layout.fillWidth: true
                        implicitHeight: 6
                        clip: true
                        readonly property bool known: job.modelData.progress >= 0

                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            color: Theme.surfaceHighest
                        }
                        Rectangle {
                            visible: parent.known
                            width: Math.max(6, parent.width * job.modelData.progress)
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            Behavior on width { Anim { duration: Theme.durMed } }
                        }
                        Rectangle {
                            id: sweep
                            visible: !parent.known
                            width: parent.width * 0.35
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            NumberAnimation on x {
                                running: sweep.visible
                                from: -sweep.width
                                to: sweep.parent.width
                                duration: 1100
                                loops: Animation.Infinite
                                easing.type: Easing.InOutCubic
                            }
                        }
                    }
                }

                FIconButton {
                    icon: "close"
                    size: 32
                    iconColor: Theme.textDim
                    tooltip: job.modelData.done ? qsTr("Dismiss") : qsTr("Cancel")
                    onClicked: job.modelData.done ? Ops.dismissJob(job.modelData.id) : Ops.cancelJob(job.modelData.id)
                }
            }
        }
    }
}
