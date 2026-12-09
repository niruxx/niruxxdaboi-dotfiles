import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import QtMultimedia

ColumnLayout {
    id: root

    property string cfg_MediaUrl
    property string cfg_MediaUrlDefault: ""
    property string cfg_MediaFolder
    property string cfg_MediaFolderDefault: ""
    property int cfg_FillMode: 0
    property int cfg_FillModeDefault: 0
    property string previewUrl: cfg_MediaUrl || ""
    readonly property bool previewIsGif: previewUrl.toLowerCase().endsWith(".gif")
    readonly property string mediaPatterns: "*.mp4 *.m4v *.mov *.webm *.mkv *.avi *.ogv *.ogg *.mpg *.mpeg *.mpe *.mpv *.m2v *.ts *.mts *.m2ts *.3gp *.3g2 *.flv *.wmv *.asf *.vob *.f4v *.gif"

    spacing: 12

    function selectMedia(url) {
        cfg_MediaUrl = url.toString()
        previewUrl = cfg_MediaUrl
        mediaGrid.currentIndex = -1
    }

    function syncSelectedTile() {
        mediaGrid.currentIndex = -1
        for (let i = 0; i < folderModel.count; ++i) {
            if (folderModel.get(i, "fileUrl") === previewUrl) {
                mediaGrid.currentIndex = i
                return
            }
        }
    }

    FileDialog {
        id: fileDialog
        title: "Choose a wallpaper video or GIF"
        nameFilters: ["Video and GIF files (" + root.mediaPatterns + ")", "All files (*)"]
        onAccepted: root.selectMedia(selectedFile)
    }

    FolderDialog {
        id: folderDialog
        title: "Choose a folder of videos and GIFs"
        onAccepted: root.cfg_MediaFolder = selectedFolder.toString()
    }

    FolderListModel {
        id: folderModel
        folder: root.cfg_MediaFolder || ""
        nameFilters: root.mediaPatterns.split(" ")
        showDirs: false
        showFiles: true
        sortField: FolderListModel.Name
    }

    VideoOutput {
        id: sharedVideoOutput
        parent: directPreview
        anchors.fill: parent
        visible: root.previewUrl !== "" && !root.previewIsGif
        fillMode: VideoOutput.PreserveAspectCrop
    }

    MediaPlayer {
        id: sharedPlayer
        source: root.previewIsGif ? "" : root.previewUrl
        videoOutput: sharedVideoOutput
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: true }
        onSourceChanged: {
            if (source.toString() !== "") Qt.callLater(function() { sharedPlayer.play() })
            else stop()
        }
        onErrorOccurred: function(error, errorString) {
            console.warn("kwalls preview: media playback failed:", errorString)
        }
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Preview finder"
        font.bold: true
    }

    Rectangle {
        id: directPreview
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 180
        Layout.preferredHeight: 180
        visible: root.previewUrl !== ""
        color: "#202124"
        radius: 8
        clip: true

        AnimatedImage {
            anchors.fill: parent
            visible: root.previewIsGif
            source: visible ? root.previewUrl : ""
            playing: visible
            cache: false
            fillMode: Image.PreserveAspectCrop
        }
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        text: root.cfg_MediaFolder ? decodeURIComponent(root.cfg_MediaFolder.replace(/^file:\/\//, "")) : "Choose a folder to browse videos and GIFs"
        opacity: 0.75
    }

    Controls.Button {
        Layout.alignment: Qt.AlignHCenter
        text: "Choose media folder…"
        onClicked: folderDialog.open()
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: "Visible video cards play muted previews while this settings window is open."
    }

    Controls.Label {
        Layout.fillWidth: true
        visible: folderModel.count === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: root.cfg_MediaFolder ? "No supported media found in this folder." : "Your video and GIF previews will appear here."
    }

    GridView {
        id: mediaGrid
        Layout.fillWidth: true
        Layout.preferredHeight: folderModel.count > 0 ? Math.min(contentHeight, 330) : 0
        cellWidth: Math.min(150, width / 3)
        cellHeight: cellWidth
        clip: true
        model: folderModel
        visible: count > 0
        cacheBuffer: 0
        onCountChanged: root.syncSelectedTile()

        delegate: Item {
            id: tile
            required property string fileName
            required property string fileUrl
            required property int index
            width: mediaGrid.cellWidth
            height: mediaGrid.cellHeight
            property bool isGif: fileName.toLowerCase().endsWith(".gif")
            property string extension: fileName.includes(".") ? fileName.split(".").pop().toUpperCase() : "MEDIA"
            property real previewSize: Math.max(48, Math.min(96, card.width - 16))

            Rectangle {
                id: card
                anchors.fill: parent
                anchors.margins: 5
                radius: 8
                color: "#202124"
                border.width: root.previewUrl === tile.fileUrl ? 3 : 1
                border.color: root.previewUrl === tile.fileUrl ? "#3584e4" : "#55585c"
                clip: true

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    width: tile.previewSize

                    Rectangle {
                        width: tile.previewSize
                        height: tile.previewSize
                        radius: 8
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: tile.isGif ? "#8b5cf6" : "#2563eb" }
                            GradientStop { position: 1.0; color: tile.isGif ? "#4c1d95" : "#172554" }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: tile.previewSize * 0.5
                            height: width
                            radius: width / 2
                            color: "#44ffffff"
                            border.color: "#99ffffff"

                            Controls.Label {
                                anchors.centerIn: parent
                                text: tile.isGif ? "GIF" : "▶"
                                font.pixelSize: tile.isGif ? tile.previewSize * 0.15 : tile.previewSize * 0.25
                                font.bold: true
                                color: "white"
                            }
                        }

                        VideoOutput {
                            id: tileVideoOutput
                            anchors.fill: parent
                            visible: !tile.isGif && tilePlayer.hasVideo
                            fillMode: VideoOutput.PreserveAspectCrop
                            z: 2

                            MediaPlayer {
                                id: tilePlayer
                                source: tile.isGif ? "" : tile.fileUrl
                                videoOutput: tileVideoOutput
                                loops: MediaPlayer.Infinite
                                audioOutput: AudioOutput { muted: true }
                                onSourceChanged: {
                                    if (source.toString() !== "") Qt.callLater(function() { tilePlayer.play() })
                                    else stop()
                                }
                                onMediaStatusChanged: {
                                    if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)
                                            && playbackState !== MediaPlayer.PlayingState) {
                                        Qt.callLater(function() { tilePlayer.play() })
                                    }
                                }
                                onErrorOccurred: function(error, errorString) {
                                    console.warn("kwalls tile preview failed:", tile.fileName, errorString)
                                }
                            }
                        }

                        AnimatedImage {
                            anchors.fill: parent
                            visible: tile.isGif
                            source: visible ? tile.fileUrl : ""
                            playing: visible
                            cache: false
                            fillMode: Image.PreserveAspectCrop
                            z: 2
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 5
                            width: formatLabel.implicitWidth + 10
                            height: 20
                            radius: 4
                            color: "#b0000000"
                            Controls.Label {
                                id: formatLabel
                                anchors.centerIn: parent
                                text: tile.extension
                                font.pixelSize: 9
                                color: "white"
                            }
                        }
                    }

                    Controls.Label {
                        width: tile.previewSize
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.isGif ? "Animated image" : "Video preview"
                        color: "white"
                        opacity: 0.75
                    }
                }

                Controls.Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 44
                    visible: root.previewUrl === tile.fileUrl
                    text: tile.isGif ? "GIF preview" : "Live preview"
                    color: "white"
                    opacity: 0.8
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 38
                    color: "#b0000000"

                    Controls.Label {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideMiddle
                        color: "white"
                        text: tile.fileName
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        mediaGrid.currentIndex = tile.index
                        root.previewUrl = tile.fileUrl
                        root.cfg_MediaUrl = tile.fileUrl
                    }
                }
            }
        }
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Selected wallpaper"
        font.bold: true
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAnywhere
        text: root.cfg_MediaUrl ? decodeURIComponent(root.cfg_MediaUrl.replace(/^file:\/\//, "")) : "No file selected"
        opacity: 0.75
    }

    Controls.Button {
        Layout.alignment: Qt.AlignHCenter
        text: "Browse for a file…"
        onClicked: fileDialog.open()
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Display mode"
        font.bold: true
    }

    Controls.ComboBox {
        Layout.fillWidth: true
        model: ["Fill and crop", "Fit", "Stretch", "Center at source size"]
        currentIndex: root.cfg_FillMode
        onActivated: root.cfg_FillMode = currentIndex
    }

    Controls.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        opacity: 0.75
        text: "Playback is muted and loops automatically. Video format and codec support depends on Qt Multimedia and the codecs installed on your system."
    }

    Item { Layout.fillHeight: true }
}
