import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// Details of one item (or a summary of several): size, dates, permissions,
// the drive it's on, and which app opens it.
FDialog {
    id: root

    required property var app
    property var paths: []
    property var info: ({})
    property string token: ""
    property real totalSize: -1
    property int files: 0
    property int folders: 0
    property var openers: []
    readonly property bool single: paths.length === 1

    width: Math.min(parent ? parent.width - 48 : 480, 480)

    function show(list) {
        paths = list;
        info = Ops.info(list[0]);
        totalSize = -1;
        token = String(Date.now());
        const needsMeasure = list.length > 1 || info.isDir;
        if (needsMeasure)
            Ops.measure(list, token);
        else
            totalSize = info.size;
        openers = single && !info.isDir ? Apps.appsFor(info.mimeType) : [];
        open();
    }

    Connections {
        target: Ops
        function onSizeReady(token, bytes, files, folders) {
            if (token !== root.token)
                return;
            root.totalSize = bytes;
            root.files = files;
            root.folders = folders;
        }
    }

    component InfoRow: RowLayout {
        property string label
        property string value
        property bool mono: false
        visible: value !== ""
        Layout.fillWidth: true
        spacing: 16
        FText {
            Layout.preferredWidth: 110
            Layout.alignment: Qt.AlignTop
            text: parent.label
            dim: true
            font.pixelSize: Theme.fsSm
        }
        TextEdit {
            Layout.fillWidth: true
            text: parent.value
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.WrapAnywhere
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.textOnAccent
            font.family: parent.mono ? Theme.monoFamily : Theme.fontFamily
            font.pixelSize: Theme.fsMd
        }
    }

    // header: icon + name
    RowLayout {
        Layout.fillWidth: true
        spacing: 16

        FileIcon {
            Layout.preferredWidth: 64
            Layout.preferredHeight: 64
            path: root.single ? root.info.path ?? "" : ""
            name: root.single ? root.info.name ?? "" : ""
            isDir: root.single ? !!root.info.isDir : true
            isLink: root.single && !!root.info.isLink
            kind: root.single ? (root.info.isDir ? "folder" : root.app.kindOf(root.info.mimeType ?? "")) : "folder"
            thumbable: root.single && (root.info.mimeType ?? "").startsWith("image/")
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            FText {
                Layout.fillWidth: true
                text: root.single ? root.info.name ?? "" : qsTr("%1 items").arg(root.paths.length)
                font.pixelSize: Theme.fsXl
                font.weight: Font.Bold
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            FText {
                text: root.single ? root.info.typeName ?? "" : qsTr("Selection")
                dim: true
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: details.implicitHeight + 32
        radius: Theme.rLg
        color: Theme.surfaceHighest

        ColumnLayout {
            id: details
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            InfoRow {
                label: qsTr("Size")
                value: {
                    if (root.totalSize < 0)
                        return qsTr("Measuring…");
                    let s = Ops.formatSize(root.totalSize);
                    if (root.single && !root.info.isDir)
                        return s;
                    const parts = [];
                    if (root.files > 0)
                        parts.push(root.files === 1 ? qsTr("1 file") : qsTr("%1 files").arg(root.files));
                    if (root.folders > 0)
                        parts.push(root.folders === 1 ? qsTr("1 folder") : qsTr("%1 folders").arg(root.folders));
                    return parts.length ? s + " · " + parts.join(", ") : s;
                }
            }
            InfoRow { label: qsTr("Location"); value: root.app.prettyPath(root.info.parent ?? ""); mono: true }
            InfoRow { label: qsTr("Link to"); value: root.single ? root.info.linkTarget ?? "" : ""; mono: true }
            InfoRow { label: qsTr("Type"); value: root.single ? (root.info.mimeType ?? "") : ""; mono: true }
            InfoRow { label: qsTr("Modified"); value: root.single ? root.app.formatDate(root.info.modified, true) : "" }
            InfoRow { label: qsTr("Created"); value: root.single && root.info.created ? root.app.formatDate(root.info.created, true) : "" }
            InfoRow { label: qsTr("Accessed"); value: root.single ? root.app.formatDate(root.info.accessed, true) : "" }
            InfoRow { label: qsTr("Owner"); value: root.single ? "%1 · %2".arg(root.info.owner ?? "").arg(root.info.group ?? "") : "" }
            InfoRow { label: qsTr("Permissions"); value: root.single ? root.info.permissions ?? "" : ""; mono: true }
        }
    }

    // executable switch (scripts, AppImages)
    RowLayout {
        visible: root.single && !root.info.isDir && !!root.info.writable
        Layout.fillWidth: true
        FText {
            Layout.fillWidth: true
            text: qsTr("Allow running as a program")
        }
        Switch {
            id: exec
            checked: !!root.info.executable
            onToggled: {
                const err = Ops.setExecutable(root.info.path, checked);
                if (err)
                    root.app.toast(err, "", true);
            }
            indicator: Rectangle {
                implicitWidth: 52
                implicitHeight: 32
                radius: 16
                color: exec.checked ? Theme.accent : Theme.surfaceHighest
                border.width: exec.checked ? 0 : 2
                border.color: Theme.border
                Behavior on color { CAnim {} }
                Rectangle {
                    x: exec.checked ? parent.width - width - 4 : (exec.pressed ? 2 : 6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: exec.pressed ? 28 : exec.checked ? 24 : 16
                    height: width
                    radius: width / 2
                    color: exec.checked ? Theme.textOnAccent : Theme.textDim
                    Behavior on x { Anim { easing.bezierCurve: Theme.curves.spring } }
                    Behavior on width { Anim { duration: Theme.durShort } }
                    FIcon {
                        anchors.centerIn: parent
                        visible: exec.checked
                        icon: "check"
                        size: 16
                        color: Theme.accent
                    }
                }
            }
        }
    }

    // drive
    ColumnLayout {
        visible: (root.info.deviceTotal ?? 0) > 0
        Layout.fillWidth: true
        spacing: 6
        readonly property real f: visible ? 1 - root.info.deviceFree / root.info.deviceTotal : 0
        RowLayout {
            Layout.fillWidth: true
            FIcon {
                icon: "hard_drive"
                size: 18
                color: Theme.textDim
            }
            FText {
                Layout.fillWidth: true
                text: root.info.deviceName || qsTr("Drive")
                dim: true
                font.pixelSize: Theme.fsSm
                elide: Text.ElideRight
            }
            FText {
                text: qsTr("%1 free of %2").arg(Ops.formatSize(root.info.deviceFree ?? 0)).arg(Ops.formatSize(root.info.deviceTotal ?? 0))
                dim: true
                font.pixelSize: Theme.fsSm
            }
        }
        Item {
            Layout.fillWidth: true
            implicitHeight: 8
            Rectangle {
                width: Math.max(8, (parent.width - 4) * parent.parent.f)
                height: 8
                radius: 4
                color: parent.parent.f > 0.92 ? Theme.error : Theme.accent
            }
            Rectangle {
                x: Math.max(8, (parent.width - 4) * parent.parent.f) + 4
                width: Math.max(0, parent.width - x)
                height: 8
                radius: 4
                color: Theme.surfaceHighest
            }
        }
    }

    // which app opens this type
    ColumnLayout {
        visible: root.openers.length > 0
        Layout.fillWidth: true
        spacing: 6
        FText {
            text: qsTr("Opens with")
            color: Theme.accent
            font.pixelSize: Theme.fsXs
            font.weight: Font.Bold
            font.letterSpacing: 1
            font.capitalization: Font.AllUppercase
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.openers.slice(0, 8)
                Rectangle {
                    id: chip
                    required property var modelData
                    property bool isDefault: modelData.isDefault
                    height: 36
                    width: chipRow.implicitWidth + 24
                    radius: isDefault ? Theme.rSm : 18
                    color: isDefault ? Theme.accentContainer : "transparent"
                    border.width: isDefault ? 0 : 1
                    border.color: Theme.border
                    Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 8
                        AppIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: chip.modelData.icon || "application-x-executable"
                            size: 20
                        }
                        FText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.name
                            font.pixelSize: Theme.fsSm
                            font.weight: chip.isDefault ? Font.DemiBold : Font.Normal
                            color: chip.isDefault ? Theme.textOnAccentContainer : Theme.text
                        }
                    }
                    StateLayer {
                        onClicked: {
                            Apps.setDefault(chip.modelData.id, root.info.mimeType);
                            root.openers = Apps.appsFor(root.info.mimeType);
                            root.app.toast(qsTr("%1 files now open with %2").arg(root.info.typeName).arg(chip.modelData.name), "", false);
                        }
                    }
                }
            }
        }
    }

    actions: [
        FButton {
            text: qsTr("Close")
            onClicked: root.close()
        }
    ]
}
