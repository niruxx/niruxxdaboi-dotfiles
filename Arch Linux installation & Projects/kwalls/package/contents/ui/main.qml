import QtQuick
import QtMultimedia
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    readonly property string mediaUrl: configuration.MediaUrl || ""
    readonly property bool isGif: mediaUrl.toLowerCase().endsWith(".gif")
    readonly property int selectedFillMode: configuration.FillMode === undefined ? 0 : configuration.FillMode
    readonly property bool sourceSizeMode: selectedFillMode === 3
    property string playbackError: ""
    property int playbackRetryCount: 0

    function startPlayback() {
        if (visible && !isGif && mediaUrl !== "") {
            player.play()
            playbackWatchdog.restart()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    VideoOutput {
        id: videoOutput
        width: root.sourceSizeMode && player.videoWidth > 0 ? player.videoWidth : parent.width
        height: root.sourceSizeMode && player.videoHeight > 0 ? player.videoHeight : parent.height
        anchors.centerIn: parent
        visible: root.mediaUrl !== "" && !root.isGif
        fillMode: root.selectedFillMode === 0 ? VideoOutput.PreserveAspectCrop
                  : root.selectedFillMode === 1 ? VideoOutput.PreserveAspectFit
                  : root.selectedFillMode === 3 ? VideoOutput.PreserveAspectFit
                  : VideoOutput.Stretch
    }

    MediaPlayer {
        id: player
        source: root.mediaUrl
        videoOutput: videoOutput
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: true }
        onSourceChanged: {
            root.playbackError = ""
            root.playbackRetryCount = 0
            playbackWatchdog.stop()
            if (source.toString() !== "") Qt.callLater(root.startPlayback)
            else stop()
        }
        onMediaStatusChanged: {
            if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)
                    && playbackState !== MediaPlayer.PlayingState) {
                Qt.callLater(root.startPlayback)
            }
        }
        onPlaybackStateChanged: {
            if (playbackState === MediaPlayer.PlayingState) {
                root.playbackRetryCount = 0
                playbackWatchdog.stop()
            }
        }
        onErrorOccurred: function(error, errorString) {
            root.playbackError = errorString
            playbackWatchdog.stop()
            console.warn("kwalls: media playback failed:", errorString)
        }
    }

    Timer {
        id: playbackWatchdog
        interval: 1800
        repeat: false
        onTriggered: {
            if (!root.visible || root.isGif || root.mediaUrl === ""
                    || player.playbackState === MediaPlayer.PlayingState
                    || player.mediaStatus === MediaPlayer.InvalidMedia) {
                return
            }

            if (root.playbackRetryCount < 2) {
                root.playbackRetryCount += 1
                player.stop()
                Qt.callLater(root.startPlayback)
                playbackWatchdog.restart()
            } else {
                root.playbackError = "Playback did not start. Check the file and installed video codecs."
            }
        }
    }

    AnimatedImage {
        width: root.sourceSizeMode && sourceSize.width > 0 ? sourceSize.width : parent.width
        height: root.sourceSizeMode && sourceSize.height > 0 ? sourceSize.height : parent.height
        anchors.centerIn: parent
        visible: root.mediaUrl !== "" && root.isGif
        source: visible ? root.mediaUrl : ""
        playing: visible && root.visible
        cache: false
        fillMode: root.selectedFillMode === 0 ? Image.PreserveAspectCrop
                  : root.selectedFillMode === 1 ? Image.PreserveAspectFit
                  : root.selectedFillMode === 3 ? Image.PreserveAspectFit
                  : Image.Stretch
    }

    Text {
        anchors.centerIn: parent
        width: parent.width * 0.8
        visible: root.playbackError !== "" && !root.isGif
        text: "Unable to play this file\n" + root.playbackError
        color: "white"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: 18
        z: 2
    }

    Text {
        anchors.centerIn: parent
        width: parent.width * 0.8
        visible: root.mediaUrl === ""
        text: "Choose a video or GIF in Wallpaper Settings"
        color: "white"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: 22
    }

    onVisibleChanged: {
        if (visible && !isGif && mediaUrl !== "") Qt.callLater(startPlayback)
        else player.pause()
    }

    onMediaUrlChanged: {
        playbackError = ""
        playbackRetryCount = 0
    }

    Component.onCompleted: {
        Qt.callLater(startPlayback)
    }
}
