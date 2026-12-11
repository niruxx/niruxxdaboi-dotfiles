import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Item count / selection on the left, free space on the drive on the right.
Item {
    id: root

    required property var browser
    readonly property var model: browser.model
    property var drive: ({})

    function refreshDrive() {
        drive = Ops.info(browser.path);
    }
    Connections {
        target: root.browser.model
        function onPathChanged() { root.refreshDrive(); }
        function onCountChanged() { driveTimer.restart(); }
    }
    Timer {
        id: driveTimer
        interval: 800
        onTriggered: root.refreshDrive()
    }
    Component.onCompleted: refreshDrive()

    implicitHeight: 40

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        spacing: 12

        FText {
            text: {
                const m = root.model;
                if (m.loading && m.count === 0)
                    return qsTr("Loading…");
                const items = m.count === 1 ? qsTr("1 item") : qsTr("%1 items").arg(m.count);
                if (m.selectionCount === 0)
                    return root.browser.searchingTree ? qsTr("%1 found").arg(items) : items;
                const size = m.selectionSize > 0 ? " · " + Ops.formatSize(m.selectionSize) : "";
                return qsTr("%1 of %2 selected").arg(m.selectionCount).arg(items) + size;
            }
            dim: root.model.selectionCount === 0
            font.pixelSize: Theme.fsSm
            font.weight: root.model.selectionCount > 0 ? Font.DemiBold : Font.Normal
            font.features: ({ "tnum": 1 })
        }

        Item { Layout.fillWidth: true }

        // M3 expressive linear progress: used track, a gap, the rest, and a stop dot
        Item {
            id: meter
            visible: (root.drive.deviceTotal ?? 0) > 0
            readonly property real frac: visible ? 1 - root.drive.deviceFree / root.drive.deviceTotal : 0
            readonly property color tone: frac > 0.92 ? Theme.error : frac > 0.8 ? Theme.warning : Theme.accent
            implicitWidth: 120
            implicitHeight: 6

            Rectangle {
                width: Math.max(height, (parent.width - 4) * meter.frac)
                height: parent.height
                radius: height / 2
                color: meter.tone
                Behavior on width { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
            }
            Rectangle {
                x: Math.max(parent.height, (parent.width - 4) * meter.frac) + 4
                width: Math.max(0, parent.width - x)
                height: parent.height
                radius: height / 2
                color: Theme.surfaceHighest
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: 4
                radius: 2
                color: meter.tone
            }
        }
        FText {
            visible: meter.visible
            text: qsTr("%1 free").arg(Ops.formatSize(root.drive.deviceFree ?? 0))
            dim: true
            font.pixelSize: Theme.fsSm
        }
    }
}
