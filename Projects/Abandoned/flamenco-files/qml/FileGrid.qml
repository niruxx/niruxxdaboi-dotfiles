import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Icon grid. Cells stretch to fill each row evenly; items spring in when a folder
// opens and slide aside when files come and go.
GridView {
    id: view

    required property var browser
    property int iconSize: 72

    readonly property int baseCell: iconSize + 44
    readonly property int cols: Math.max(1, Math.floor(width / baseCell))

    model: browser.model
    cellWidth: Math.floor(width / cols)
    cellHeight: iconSize + 34 + Math.round(Theme.fsMd * 2.7)
    interactive: false
    clip: true
    topMargin: 8
    bottomMargin: 72
    boundsBehavior: Flickable.StopAtBounds
    reuseItems: true
    cacheBuffer: cellHeight * 4
    currentIndex: browser.currentIndex
    highlightFollowsCurrentItem: false

    // Created by the Loader over a folder that's already loaded (switching views),
    // the view can miss its first layout and stack every row at the top: lay out
    // again once it has its size.
    Component.onCompleted: Qt.callLater(forceLayout)
    onWidthChanged: Qt.callLater(forceLayout)

    FScrollBar.vertical: FScrollBar {}
    SmoothWheel {
        view: view
        acceptedModifiers: Qt.NoModifier
    }

    // ctrl + wheel zooms
    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        onWheel: event => view.browser.app.zoom(event.angleDelta.y > 0 ? 1 : -1)
    }

    // rows touched by a rubber band (content coordinates)
    function indexesIn(r) {
        const out = [];
        const c0 = Math.max(0, Math.floor(r.x / cellWidth));
        const c1 = Math.min(cols - 1, Math.floor((r.x + r.width) / cellWidth));
        const r0 = Math.max(0, Math.floor(r.y / cellHeight));
        const r1 = Math.floor((r.y + r.height) / cellHeight);
        for (let row = r0; row <= r1; row++)
            for (let col = c0; col <= c1; col++) {
                const i = row * cols + col;
                if (i < count)
                    out.push(i);
            }
        return out;
    }

    function step(key) {
        switch (key) {
        case Qt.Key_Left: return -1;
        case Qt.Key_Right: return 1;
        case Qt.Key_Up: return -cols;
        case Qt.Key_Down: return cols;
        case Qt.Key_PageUp: return -cols * Math.max(1, Math.floor(height / cellHeight));
        case Qt.Key_PageDown: return cols * Math.max(1, Math.floor(height / cellHeight));
        }
        return 0;
    }

    populate: Transition {
        id: pop
        SequentialAnimation {
            PropertyAction { property: "opacity"; value: 0 }
            PropertyAction { property: "scale"; value: 0.86 }
            PauseAnimation { duration: Math.min(pop.ViewTransition.index, 24) * Theme.dur(9) }
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 1; duration: Theme.durMed }
                NumberAnimation { property: "scale"; to: 1; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
            }
        }
    }
    add: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durMed }
            NumberAnimation { property: "scale"; from: 0.6; to: 1; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        }
    }
    remove: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; to: 0; duration: Theme.durShort }
            NumberAnimation { property: "scale"; to: 0.7; duration: Theme.durShort }
        }
    }
    displaced: Transition {
        NumberAnimation { properties: "x,y"; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        NumberAnimation { properties: "opacity,scale"; to: 1; duration: Theme.durShort }
    }
    move: displaced

    delegate: Item {
        id: cell

        required property int index
        required property string path
        required property string name
        required property bool isDir
        required property bool isLink
        required property bool selected
        required property string mimeType
        required property string kind
        required property bool thumbable
        required property bool isHidden

        width: view.cellWidth
        height: view.cellHeight

        FileItem {
            id: item
            anchors.fill: parent
            anchors.margins: 4
            browser: view.browser
            index: cell.index
            path: cell.path
            name: cell.name
            isDir: cell.isDir
            selected: cell.selected
            mimeType: cell.mimeType
            radius: Theme.rLg
            opacity: cell.isHidden ? 0.6 : 1

            scale: item.hovered && Theme.hoverZoom && !cell.selected ? 1.03 : 1
            Behavior on scale { Anim { easing.bezierCurve: Theme.curves.springFast } }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 10
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                anchors.bottomMargin: 6
                spacing: 6

                FileIcon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: view.iconSize
                    Layout.preferredHeight: view.iconSize
                    path: cell.path
                    name: cell.name
                    kind: cell.kind
                    isDir: cell.isDir
                    isLink: cell.isLink
                    thumbable: cell.thumbable
                    showThumbnail: view.browser.app.prefs.thumbnails
                }

                FText {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: cell.name
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignTop
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: cell.selected || item.hovered ? 3 : 2
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fsMd
                    font.weight: cell.selected ? Font.DemiBold : Font.Normal
                    color: cell.selected ? Theme.textOnAccentContainer : Theme.text
                }
            }

            // selection check: springs in on the corner
            Rectangle {
                x: 6
                y: 6
                width: 22
                height: 22
                radius: 11
                color: Theme.accent
                scale: cell.selected ? 1 : 0
                visible: scale > 0
                Behavior on scale { Anim { duration: Theme.durMed; easing.bezierCurve: Theme.curves.springFast } }
                FIcon {
                    anchors.centerIn: parent
                    icon: "check"
                    size: 16
                    weight: 700
                    color: Theme.textOnAccent
                }
            }
        }
    }
}
