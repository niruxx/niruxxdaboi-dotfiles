import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// The folder of the current document (or one opened with "Open folder") as a
// tree. Click a file to open it; folders expand in place.
Item {
    id: root

    required property var app
    readonly property string folder: app.treeFolder
    readonly property string currentPath: app.current && !app.current.document.untitled ? app.current.document.path : ""

    FileTree {
        id: tree
        folder: root.folder
        showHidden: root.app.prefs.showHidden
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.bottomMargin: 8
        spacing: 4

        // header: the folder, and what you can do with it
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.topMargin: 2
            spacing: 6

            FIcon {
                icon: root.app.pinnedFolder ? "folder_special" : "folder"
                color: Theme.accent
                fill: 1
                size: 20
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                FText {
                    Layout.fillWidth: true
                    text: App.fileName(root.folder) || "/"
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                FText {
                    Layout.fillWidth: true
                    text: App.prettyPath(App.parentOf(root.folder))
                    dim: true
                    font.pixelSize: Theme.fsXs
                    elide: Text.ElideMiddle
                }
            }
            FIconButton {
                visible: root.app.pinnedFolder !== ""
                icon: "keep_off"
                size: 30
                iconColor: Theme.textDim
                tooltip: qsTr("Follow the current file")
                onClicked: root.app.pinnedFolder = ""
            }
            FIconButton {
                id: moreButton
                icon: "more_horiz"
                size: 30
                iconColor: Theme.textDim
                onClicked: folderMenu.popup(moreButton, 0, moreButton.height + 4)
            }
        }

        TreeView {
            id: view
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: tree
            rootIndex: tree.folderIndex
            boundsBehavior: Flickable.StopAtBounds
            // QFileSystemModel has name, size, type and date columns: only the name
            columnWidthProvider: column => column === 0 ? view.width : 0
            ScrollBar.vertical: FScrollBar {}

            SmoothWheel {
                view: view
            }

            delegate: Item {
                id: row
                required property TreeView treeView
                required property bool isTreeNode
                required property bool expanded
                required property bool hasChildren
                required property int depth
                required property int row
                required property int column
                required property string fileName
                required property string filePath
                required property bool isDir
                required property string kind
                readonly property bool current: filePath === root.currentPath

                implicitWidth: view.width
                implicitHeight: 32

                Rectangle {
                    anchors.fill: parent
                    anchors.rightMargin: 4
                    anchors.topMargin: 1
                    anchors.bottomMargin: 1
                    radius: row.current ? Theme.rMd : height / 2
                    color: row.current ? Theme.accentContainer : sl.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                    Behavior on color { CAnim { duration: Theme.durShort } }
                    Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6 + row.depth * 14
                        anchors.rightMargin: 8
                        spacing: 4

                        FIcon {
                            icon: "chevron_right"
                            size: 18
                            opacity: row.isDir ? 1 : 0
                            color: Theme.textDim
                            rotation: row.expanded ? 90 : 0
                            Behavior on rotation { Anim { duration: Theme.durMed; easing.bezierCurve: Theme.curves.spring } }
                        }
                        FIcon {
                            icon: row.isDir && row.expanded ? "folder_open" : Theme.kindIcon(row.kind)
                            size: 18
                            fill: row.current ? 1 : 0
                            color: row.current ? Theme.textOnContainer : Theme.kindColor(row.kind)
                        }
                        FText {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            text: row.fileName
                            elide: Text.ElideMiddle
                            font.pixelSize: Theme.fsSm + 1
                            font.weight: row.current ? Font.DemiBold : Font.Normal
                            color: row.current ? Theme.textOnContainer : row.fileName.startsWith(".") ? Theme.textDim : Theme.text
                        }
                    }

                    StateLayer {
                        id: sl
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                itemMenu.show(row.filePath, row.isDir);
                            else if (row.isDir)
                                row.treeView.toggleExpanded(row.row);
                            else
                                root.app.openFile(row.filePath, true);
                        }
                    }
                }
            }
        }
    }

    function promptNew(folderPath, dir) {
        root.app.dialogs.prompt({
            title: dir ? qsTr("New folder") : qsTr("New file"),
            icon: dir ? "create_new_folder" : "note_add",
            text: dir ? qsTr("New folder") : qsTr("untitled.txt"),
            selectBase: !dir,
            confirm: qsTr("Create"),
            accept: name => {
                const err = dir ? App.createFolder(folderPath, name) : App.createFile(folderPath, name);
                if (!err && !dir)
                    root.app.openFile(folderPath + "/" + name.trim(), true);
                return err;
            }
        });
    }

    FMenu {
        id: folderMenu
        FMenuItem { text: qsTr("New file…"); glyph: "note_add"; onTriggered: root.promptNew(root.folder, false) }
        FMenuItem { text: qsTr("New folder…"); glyph: "create_new_folder"; onTriggered: root.promptNew(root.folder, true) }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Open folder…"); glyph: "folder_open"; onTriggered: root.app.openFolderDialog() }
        FMenuItem { text: qsTr("Up one folder"); glyph: "arrow_upward"; enabled: root.folder !== "/"; onTriggered: root.app.pinnedFolder = App.parentOf(root.folder) }
        FMenuItem { text: qsTr("Hidden files"); checkable: true; checked: root.app.prefs.showHidden; onTriggered: root.app.prefs.showHidden = !root.app.prefs.showHidden }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Show in Files"); glyph: "folder_open"; onTriggered: App.showInFiles(root.folder) }
        FMenuItem { text: qsTr("Open terminal here"); glyph: "terminal"; onTriggered: App.openTerminal(root.folder, Shell.general.terminal ?? "") }
    }

    FMenu {
        id: itemMenu
        property string path: ""
        property bool dir: false
        function show(p, d) {
            path = p;
            dir = d;
            popup();
        }
        FMenuItem { visible: !itemMenu.dir; text: qsTr("Open"); glyph: "file_open"; onTriggered: root.app.openFile(itemMenu.path, true) }
        FMenuItem { visible: itemMenu.dir; text: qsTr("Show this folder"); glyph: "folder_special"; onTriggered: root.app.pinnedFolder = itemMenu.path }
        FMenuItem { visible: itemMenu.dir; text: qsTr("New file here…"); glyph: "note_add"; onTriggered: root.promptNew(itemMenu.path, false) }
        FMenuItem { text: qsTr("Copy path"); glyph: "content_copy"; onTriggered: App.copyText(itemMenu.path) }
        FMenuItem { text: qsTr("Show in Files"); glyph: "folder_open"; onTriggered: App.showInFiles(itemMenu.path) }
        FMenuItem { visible: !itemMenu.dir; text: qsTr("Open with default app"); glyph: "open_in_new"; onTriggered: App.openExternally(itemMenu.path) }
    }
}
