import QtQuick
import Flamenco.Backend
import Flamenco.Files

// A file's picture: its thumbnail when there is one, otherwise a tonal shape with
// a Material Symbol in the color of its kind (folders get the accent and, for the
// standard folders, their own symbol).
Item {
    id: root

    property string path
    property string name
    property string kind: "file"
    property bool isDir: false
    property bool isLink: false
    property bool thumbable: false
    property bool showThumbnail: true
    property bool compact: false     // list rows: no extension badge

    readonly property color tint: Theme.kindColor(kind)
    readonly property string special: isDir ? Places.iconFor(path) : ""
    readonly property string ext: {
        if (isDir || compact)
            return "";
        const i = name.lastIndexOf(".");
        return i > 0 && name.length - i <= 6 ? name.slice(i + 1).toUpperCase() : "";
    }
    readonly property bool hasThumb: thumb.status === Image.Ready

    implicitWidth: 64
    implicitHeight: 64

    // ── folders: drawn as two layers (back with a tab, front body), standard
    // folders carry their symbol on the front ──
    Item {
        id: folderShape
        anchors.centerIn: parent
        width: root.width
        height: Math.round(root.width * 0.8)
        visible: root.isDir
        readonly property real r: Math.max(3, Math.round(width * 0.13 * Math.max(0.4, Theme.round)))
        readonly property color back: Theme.mix(root.tint, Theme.bg, Theme.dark ? 0.42 : 0.28)

        Rectangle {
            x: 0
            y: 0
            width: parent.width * 0.44
            height: parent.height * 0.3
            radius: folderShape.r * 0.8
            color: folderShape.back
        }
        Rectangle {
            y: parent.height * 0.1
            width: parent.width
            height: parent.height * 0.9
            radius: folderShape.r
            color: folderShape.back
        }
        Rectangle {
            id: front
            y: parent.height * 0.24
            width: parent.width
            height: parent.height * 0.76
            radius: folderShape.r
            color: root.tint
            // a soft highlight along the top edge
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: parent.radius
                anchors.rightMargin: parent.radius
                height: 1
                color: Qt.lighter(root.tint, 1.25)
                opacity: 0.6
            }
            FIcon {
                visible: root.special !== "" && root.width >= 40
                anchors.centerIn: parent
                icon: root.special
                size: Math.round(root.width * 0.34)
                fill: 1
                color: Theme.alpha(Theme.bg, 0.7)
            }
        }
    }

    // ── files without a thumbnail: tonal rounded shape + symbol ──
    Rectangle {
        id: tile
        visible: !root.isDir && !root.hasThumb
        anchors.centerIn: parent
        width: Math.round(root.width * 0.8)
        height: Math.round(root.height * 0.92)
        radius: Math.max(6, Math.round(width * 0.24 * Theme.round))
        color: Theme.alpha(root.tint, Theme.dark ? 0.2 : 0.16)
        border.width: 1
        border.color: Theme.alpha(root.tint, 0.22)

        FIcon {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.ext !== "" && root.width >= 48 ? -Math.round(root.height * 0.08) : 0
            icon: Theme.kindIcon(root.kind)
            size: Math.round(root.width * 0.42)
            fill: 1
            color: root.tint
        }

        Rectangle {
            visible: root.ext !== "" && root.width >= 48
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(parent.height * 0.1)
            width: Math.min(parent.width - 8, extLabel.implicitWidth + 12)
            height: Math.max(16, Math.round(root.height * 0.2))
            radius: height / 2
            color: root.tint
            FText {
                id: extLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.parent.width - 14)
                text: root.ext
                color: Theme.bg
                font.pixelSize: Math.max(9, Math.round(root.height * 0.12))
                font.weight: Font.Bold
                font.letterSpacing: 0.5
                elide: Text.ElideRight
            }
        }
    }

    // ── thumbnail (the provider rounds its corners) ──
    Image {
        id: thumb
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: true
        sourceSize: Qt.size(root.width <= 128 ? 128 : 256, root.width <= 128 ? 128 : 256)
        source: root.thumbable && root.showThumbnail && !root.isDir ? "image://thumb/" + encodeURIComponent(root.path) + "?r=" + (0.09 * Math.max(0.3, Theme.round)).toFixed(3) : ""
        opacity: root.hasThumb ? 1 : 0
        scale: root.hasThumb ? 1 : 0.9
        Behavior on opacity { Anim {} }
        Behavior on scale { Anim { easing.bezierCurve: Theme.curves.spring } }
    }
    Rectangle {
        visible: root.hasThumb
        anchors.centerIn: parent
        width: thumb.paintedWidth
        height: thumb.paintedHeight
        radius: Math.min(width, height) * 0.09 * Math.max(0.3, Theme.round)
        color: "transparent"
        border.width: 1
        border.color: Theme.alpha(Theme.text, 0.12)
    }

    // ── symlink badge ──
    Rectangle {
        visible: root.isLink
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.max(16, Math.round(root.width * 0.3))
        height: width
        radius: width / 2
        color: Theme.surfaceHighest
        border.width: 2
        border.color: Theme.surface
        FIcon {
            anchors.centerIn: parent
            icon: "link"
            size: Math.round(parent.width * 0.62)
            color: Theme.text
        }
    }
}
