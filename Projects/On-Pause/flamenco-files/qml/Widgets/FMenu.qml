import QtQuick
import QtQuick.Controls.Basic
import Flamenco.Files

// M3 menu: a rounded surface that springs open from where it was summoned.
Menu {
    id: root

    padding: 6
    margins: 8
    overlap: 6
    implicitWidth: Math.max(240, contentWidth + leftPadding + rightPadding)
    transformOrigin: Item.TopLeft

    delegate: FMenuItem {}

    background: Item {
        implicitWidth: 240
        Shadow {
            anchors.fill: parent
            radius: Theme.rMd
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.rMd
            color: Theme.surfaceHigh
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.6)
        }
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durShort }
            NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.durMed; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durShort }
    }
}
