import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Details list with sortable columns.
ListView {
    id: view

    required property var browser
    property int iconSize: 28

    readonly property int rowHeight: Math.max(40, iconSize + 14)
    readonly property bool wide: width > 720
    readonly property int sizeW: 96
    readonly property int dateW: 150
    readonly property int typeW: wide ? 170 : 0

    model: browser.model
    interactive: false
    clip: true
    bottomMargin: 72
    boundsBehavior: Flickable.StopAtBounds
    reuseItems: true
    cacheBuffer: rowHeight * 10
    currentIndex: browser.currentIndex
    highlightFollowsCurrentItem: false
    headerPositioning: ListView.OverlayHeader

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
    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        onWheel: event => view.browser.app.zoom(event.angleDelta.y > 0 ? 1 : -1)
    }

    function indexesIn(r) {
        const out = [];
        const r0 = Math.max(0, Math.floor(r.y / rowHeight));
        const r1 = Math.min(count - 1, Math.floor((r.y + r.height) / rowHeight));
        for (let i = r0; i <= r1; i++)
            out.push(i);
        return out;
    }

    function step(key) {
        switch (key) {
        case Qt.Key_Up: return -1;
        case Qt.Key_Down: return 1;
        case Qt.Key_PageUp: return -Math.max(1, Math.floor(height / rowHeight) - 1);
        case Qt.Key_PageDown: return Math.max(1, Math.floor(height / rowHeight) - 1);
        }
        return 0;
    }

    header: Rectangle {
        z: 3
        width: view.width
        height: 40
        color: Theme.surface

        component Column: Item {
            id: col
            property string label
            property string key
            property int align: Text.AlignLeft
            readonly property bool active: view.browser.app.prefs.sortKey === key
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                radius: Theme.rSm
                color: colMouse.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4
                layoutDirection: col.align === Text.AlignRight ? Qt.RightToLeft : Qt.LeftToRight
                FText {
                    text: col.label
                    font.pixelSize: Theme.fsSm
                    font.weight: Font.Bold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 0.6
                    color: col.active ? Theme.accent : Theme.textDim
                }
                FIcon {
                    visible: col.active
                    icon: view.browser.app.prefs.sortDescending ? "arrow_downward" : "arrow_upward"
                    size: 14
                    color: Theme.accent
                }
                Item { Layout.fillWidth: true }
            }
            MouseArea {
                id: colMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: view.browser.app.sortBy(col.key)
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 16
            spacing: 0
            Column { label: qsTr("Name"); key: "name"; Layout.fillWidth: true; Layout.leftMargin: view.iconSize + 12 }
            Column { label: qsTr("Size"); key: "size"; align: Text.AlignRight; Layout.preferredWidth: view.sizeW }
            Column { label: qsTr("Modified"); key: "modified"; Layout.preferredWidth: view.dateW; Layout.leftMargin: 8 }
            Column { label: qsTr("Type"); key: "type"; visible: view.wide; Layout.preferredWidth: view.typeW }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            height: 1
            color: Theme.alpha(Theme.border, 0.6)
        }
    }

    // Rows slide through `slide` (a Translate), never x / y: a view transition
    // that animates x or y takes over positioning, and rows would pile up at the top.
    add: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durMed }
            NumberAnimation { property: "slide"; from: -24; to: 0; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        }
    }
    remove: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: Theme.durShort }
    }
    displaced: Transition {
        NumberAnimation { property: "y"; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
        NumberAnimation { properties: "opacity"; to: 1; duration: Theme.durShort }
    }
    populate: Transition {
        id: pop
        SequentialAnimation {
            PropertyAction { property: "opacity"; value: 0 }
            PauseAnimation { duration: Math.min(pop.ViewTransition.index, 20) * Theme.dur(10) }
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 1; duration: Theme.durMed }
                NumberAnimation { property: "slide"; from: 16; to: 0; duration: Theme.durLong; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curves.spring }
            }
        }
    }

    delegate: Item {
        id: row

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
        required property real size
        required property int childCount
        required property var modified
        required property string typeName
        required property string parentPath

        property real slide: 0

        width: view.width
        height: view.rowHeight
        transform: Translate { x: row.slide }

        FileItem {
            id: item
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 12
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            browser: view.browser
            index: row.index
            path: row.path
            name: row.name
            isDir: row.isDir
            selected: row.selected
            mimeType: row.mimeType
            radius: height / 2
            opacity: row.isHidden ? 0.6 : 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 4
                spacing: 0

                FileIcon {
                    Layout.preferredWidth: view.iconSize
                    Layout.preferredHeight: view.iconSize
                    path: row.path
                    name: row.name
                    kind: row.kind
                    isDir: row.isDir
                    isLink: row.isLink
                    thumbable: row.thumbable
                    showThumbnail: view.browser.app.prefs.thumbnails
                    compact: true
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    spacing: 0
                    FText {
                        Layout.fillWidth: true
                        text: row.name
                        elide: Text.ElideMiddle
                        font.weight: row.selected ? Font.DemiBold : Font.Normal
                        color: row.selected ? Theme.textOnAccentContainer : Theme.text
                    }
                    // search results: where the file is
                    FText {
                        visible: view.browser.searchingTree
                        Layout.fillWidth: true
                        text: view.browser.app.prettyPath(row.parentPath)
                        dim: true
                        font.pixelSize: Theme.fsXs
                        elide: Text.ElideMiddle
                    }
                }
                FText {
                    Layout.preferredWidth: view.sizeW
                    horizontalAlignment: Text.AlignRight
                    text: row.isDir ? (row.childCount < 0 ? "—" : row.childCount === 1 ? qsTr("1 item") : qsTr("%1 items").arg(row.childCount)) : Ops.formatSize(row.size)
                    dim: true
                    font.pixelSize: Theme.fsSm
                    font.features: ({ "tnum": 1 })
                }
                FText {
                    Layout.preferredWidth: view.dateW
                    Layout.leftMargin: 16
                    text: view.browser.app.formatDate(row.modified)
                    dim: true
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fsSm
                    font.features: ({ "tnum": 1 })
                }
                FText {
                    visible: view.wide
                    Layout.preferredWidth: view.typeW
                    text: row.typeName
                    dim: true
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fsSm
                }
            }
        }
    }
}
