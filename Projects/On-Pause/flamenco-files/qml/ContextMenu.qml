import QtQuick
import QtQuick.Controls.Basic
import Flamenco.Backend
import Flamenco.Files

// Every right-click menu: items, a folder (or its empty space), the view
// options, "New", drives and the Trash.
Item {
    id: root

    required property var app

    // what the item menu acts on
    property var browser: null
    property var paths: []
    property var first: ({})
    property var openers: []
    readonly property bool single: paths.length === 1
    readonly property bool inTrash: browser?.model.isTrash ?? false
    readonly property bool allDirs: paths.length > 0 && paths.every(p => Ops.isDir(p))
    readonly property bool anyArchive: !inTrash && paths.some(p => Ops.isArchive(p))

    // what the folder menu acts on
    property string folderPath: ""
    readonly property bool folderIsCurrent: folderPath === (browser?.path ?? "")

    property var drive: ({})

    function showItem(b, pos) {
        browser = b;
        paths = b.model.selectedPaths();
        if (paths.length === 0)
            return;
        first = b.model.get(b.model.indexOf(paths[0]));
        openers = !inTrash && !allDirs && first.mimeType ? Apps.appsFor(first.mimeType) : [];
        if (pos)
            itemMenu.popup(pos.x, pos.y);
        else
            itemMenu.popup();
    }

    function showFolder(b, path) {
        browser = b;
        folderPath = path;
        folderMenu.popup();
    }

    function showView(b, anchor) {
        browser = b;
        viewMenu.popup(anchor, anchor.width - viewMenu.width, anchor.height + 4);
    }

    function showNew(anchor) {
        browser = app.current;
        newMenu.popup(anchor, 0, anchor.height + 4);
    }

    function showDrive(d) {
        drive = d;
        driveMenu.popup();
    }

    function showTrash() {
        trashMenu.popup();
    }

    // ── a file / folder / selection ──
    FMenu {
        id: itemMenu

        FMenuItem {
            visible: !root.inTrash
            text: root.allDirs ? qsTr("Open") : root.openers.length > 0 ? qsTr("Open with %1").arg(root.openers[0].name) : qsTr("Open")
            glyph: "open_in_new"
            appIcon: !root.allDirs && root.openers.length > 0 ? root.openers[0].icon || "application-x-executable" : ""
            hint: "Enter"
            onTriggered: root.browser.openSelection()
        }
        FMenuItem {
            visible: root.allDirs && !root.inTrash
            text: root.single ? qsTr("Open in new tab") : qsTr("Open in new tabs")
            glyph: "tab"
            onTriggered: root.paths.forEach(p => root.app.newTab(p, false))
        }
        FMenu {
            id: openWith
            title: qsTr("Open with")
            enabled: !root.allDirs && !root.inTrash

            Instantiator {
                model: root.openers
                delegate: FMenuItem {
                    required property var modelData
                    text: modelData.name + (modelData.isDefault ? "  ·  " + qsTr("default") : "")
                    appIcon: modelData.icon || "application-x-executable"
                    onTriggered: Apps.launch(modelData.id, root.paths)
                }
                onObjectAdded: (i, obj) => openWith.insertItem(i, obj)
                onObjectRemoved: (i, obj) => openWith.removeItem(obj)
            }
            MenuSeparatorLine {}
            FMenuItem {
                text: qsTr("Other app…")
                glyph: "apps"
                onTriggered: root.app.dialogs.chooseApp(root.paths, root.first.mimeType, root.first.typeName)
            }
        }
        FMenuItem {
            visible: root.inTrash
            text: qsTr("Restore")
            glyph: "restore_from_trash"
            onTriggered: Ops.restore(root.paths)
        }

        MenuSeparatorLine {}

        FMenuItem {
            visible: !root.inTrash
            text: qsTr("Cut")
            glyph: "content_cut"
            hint: "Ctrl+X"
            onTriggered: Ops.copyToClipboard(root.paths, true)
        }
        FMenuItem {
            text: qsTr("Copy")
            glyph: "content_copy"
            hint: "Ctrl+C"
            onTriggered: Ops.copyToClipboard(root.paths, false)
        }
        FMenuItem {
            text: root.single ? qsTr("Copy path") : qsTr("Copy paths")
            glyph: "link"
            hint: "Ctrl+Shift+C"
            onTriggered: Ops.copyText(root.paths.join("\n"))
        }
        FMenuItem {
            visible: root.allDirs && root.single && !root.inTrash
            text: qsTr("Paste into folder")
            glyph: "content_paste_go"
            enabled: Ops.clipboardHasFiles
            onTriggered: Ops.paste(root.paths[0])
        }

        MenuSeparatorLine {}

        FMenuItem {
            visible: root.single && !root.inTrash
            text: qsTr("Rename…")
            glyph: "edit"
            hint: "F2"
            enabled: root.browser?.model.writable ?? false
            onTriggered: root.app.rename(root.browser)
        }
        FMenuItem {
            visible: root.anyArchive
            text: qsTr("Extract here")
            glyph: "unarchive"
            onTriggered: Ops.extract(root.paths.filter(p => Ops.isArchive(p)), root.browser.path)
        }
        FMenuItem {
            visible: !root.inTrash
            text: qsTr("Compress…")
            glyph: "folder_zip"
            enabled: root.browser?.model.writable ?? false
            onTriggered: root.app.promptCompress(root.browser, root.paths)
        }
        FMenuItem {
            visible: root.single && !root.inTrash
            text: qsTr("Make link")
            glyph: "add_link"
            enabled: root.browser?.model.writable ?? false
            onTriggered: {
                const err = Ops.makeLink(root.paths[0], root.browser.path);
                if (err)
                    root.app.toast(err, "", true);
            }
        }
        FMenuItem {
            visible: root.allDirs && root.single && !root.inTrash
            text: Places.isBookmarked(root.paths[0] ?? "") ? qsTr("Remove bookmark") : qsTr("Bookmark")
            glyph: Places.isBookmarked(root.paths[0] ?? "") ? "bookmark_remove" : "bookmark_add"
            onTriggered: Places.isBookmarked(root.paths[0]) ? Places.removeBookmark(root.paths[0]) : Places.addBookmark(root.paths[0])
        }
        FMenuItem {
            visible: root.allDirs && root.single && !root.inTrash
            text: qsTr("Open terminal here")
            glyph: "terminal"
            onTriggered: Ops.openTerminal(root.paths[0], Shell.general.terminal)
        }
        FMenuItem {
            visible: root.searchHit
            text: qsTr("Show in folder")
            glyph: "folder_open"
            onTriggered: root.browser.navigate(Ops.parentOf(root.paths[0]), root.paths[0])
        }

        MenuSeparatorLine {}

        FMenuItem {
            visible: !root.inTrash
            text: qsTr("Move to Trash")
            glyph: "delete"
            hint: "Del"
            danger: true
            onTriggered: Ops.trash(root.paths)
        }
        FMenuItem {
            text: qsTr("Delete permanently…")
            glyph: "delete_forever"
            hint: root.inTrash ? "Del" : "Shift+Del"
            danger: true
            onTriggered: root.app.confirmDelete(root.paths)
        }

        MenuSeparatorLine {}

        FMenuItem {
            text: qsTr("Properties")
            glyph: "info"
            hint: "Alt+Enter"
            onTriggered: root.app.properties(root.paths)
        }
    }
    readonly property bool searchHit: single && (browser?.searchingTree ?? false)

    // ── a folder, or the empty space in one ──
    FMenu {
        id: folderMenu

        FMenuItem {
            visible: !root.folderIsCurrent
            text: qsTr("Open in new tab")
            glyph: "tab"
            onTriggered: root.app.newTab(root.folderPath, false)
        }
        FMenuItem {
            visible: root.folderIsCurrent
            text: qsTr("New folder…")
            glyph: "create_new_folder"
            hint: "Ctrl+Shift+N"
            enabled: root.browser?.model.writable ?? false
            onTriggered: root.app.promptNewFolder(root.browser)
        }
        FMenuItem {
            visible: root.folderIsCurrent
            text: qsTr("New file…")
            glyph: "note_add"
            enabled: root.browser?.model.writable ?? false
            onTriggered: root.app.promptNewFile(root.browser)
        }
        FMenuItem {
            text: Ops.clipboardCount > 1 ? qsTr("Paste %1 items").arg(Ops.clipboardCount) : qsTr("Paste")
            glyph: "content_paste"
            hint: root.folderIsCurrent ? "Ctrl+V" : ""
            enabled: Ops.clipboardHasFiles && Ops.exists(root.folderPath)
            onTriggered: Ops.paste(root.folderPath)
        }
        FMenuItem {
            visible: root.folderIsCurrent
            text: qsTr("Select all")
            glyph: "select_all"
            hint: "Ctrl+A"
            onTriggered: root.browser.model.selectAll()
        }

        MenuSeparatorLine {}

        FMenuItem {
            text: qsTr("Open terminal here")
            glyph: "terminal"
            hint: root.folderIsCurrent ? "F4" : ""
            onTriggered: Ops.openTerminal(root.folderPath, Shell.general.terminal)
        }
        FMenuItem {
            text: qsTr("Copy path")
            glyph: "link"
            onTriggered: Ops.copyText(root.folderPath)
        }
        FMenuItem {
            text: Places.isBookmarked(root.folderPath) ? qsTr("Remove bookmark") : qsTr("Bookmark")
            glyph: Places.isBookmarked(root.folderPath) ? "bookmark_remove" : "bookmark_add"
            hint: root.folderIsCurrent ? "Ctrl+D" : ""
            onTriggered: Places.isBookmarked(root.folderPath) ? Places.removeBookmark(root.folderPath) : Places.addBookmark(root.folderPath)
        }
        FMenuItem {
            visible: root.folderIsCurrent
            text: qsTr("Show hidden files")
            checkable: true
            checked: root.app.prefs.showHidden
            hint: "Ctrl+H"
            onTriggered: root.app.prefs.showHidden = !root.app.prefs.showHidden
        }

        MenuSeparatorLine {}

        FMenuItem {
            text: qsTr("Properties")
            glyph: "info"
            onTriggered: root.app.properties([root.folderPath])
        }
    }

    // ── view options (the ⋮ button) ──
    FMenu {
        id: viewMenu

        FMenuItem {
            text: qsTr("Show hidden files")
            checkable: true
            checked: root.app.prefs.showHidden
            hint: "Ctrl+H"
            onTriggered: root.app.prefs.showHidden = !root.app.prefs.showHidden
        }
        FMenuItem {
            text: qsTr("Show thumbnails")
            checkable: true
            checked: root.app.prefs.thumbnails
            onTriggered: root.app.prefs.thumbnails = !root.app.prefs.thumbnails
        }
        FMenuItem {
            text: qsTr("Folders first")
            checkable: true
            checked: root.app.prefs.foldersFirst
            onTriggered: root.app.prefs.foldersFirst = !root.app.prefs.foldersFirst
        }
        FMenuItem {
            text: qsTr("Open with one click")
            checkable: true
            checked: root.app.prefs.singleClick
            onTriggered: root.app.prefs.singleClick = !root.app.prefs.singleClick
        }

        MenuSeparatorLine {}

        FMenu {
            id: sortMenu
            title: qsTr("Sort by")
            Instantiator {
                model: [
                    { key: "name", label: qsTr("Name") },
                    { key: "modified", label: qsTr("Date modified") },
                    { key: "size", label: qsTr("Size") },
                    { key: "type", label: qsTr("Type") }
                ]
                delegate: FMenuItem {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: root.app.prefs.sortKey === modelData.key
                    onTriggered: root.app.prefs.sortKey = modelData.key
                }
                onObjectAdded: (i, obj) => sortMenu.insertItem(i, obj)
                onObjectRemoved: (i, obj) => sortMenu.removeItem(obj)
            }
            MenuSeparatorLine {}
            FMenuItem {
                text: qsTr("Reversed")
                checkable: true
                checked: root.app.prefs.sortDescending
                onTriggered: root.app.prefs.sortDescending = !root.app.prefs.sortDescending
            }
        }
        FMenuItem {
            text: qsTr("Zoom in")
            glyph: "zoom_in"
            hint: "Ctrl++"
            onTriggered: root.app.zoom(1)
        }
        FMenuItem {
            text: qsTr("Zoom out")
            glyph: "zoom_out"
            hint: "Ctrl+−"
            onTriggered: root.app.zoom(-1)
        }

        MenuSeparatorLine {}

        FMenuItem {
            text: qsTr("Reload")
            glyph: "refresh"
            hint: "F5"
            onTriggered: root.browser.model.reload()
        }
        FMenuItem {
            visible: Shell.shellInstalled
            text: qsTr("Shell appearance…")
            glyph: "palette"
            onTriggered: Shell.openShellSettings("appearance")
        }
        FMenuItem {
            text: qsTr("Keyboard shortcuts")
            glyph: "keyboard"
            hint: "Ctrl+?"
            onTriggered: root.app.showShortcuts()
        }
    }

    // ── New ──
    FMenu {
        id: newMenu

        FMenuItem {
            text: qsTr("Folder")
            glyph: "create_new_folder"
            hint: "Ctrl+Shift+N"
            onTriggered: root.app.promptNewFolder(root.browser)
        }
        FMenuItem {
            text: qsTr("Empty file")
            glyph: "note_add"
            onTriggered: root.app.promptNewFile(root.browser)
        }
        FMenuItem {
            text: qsTr("Tab")
            glyph: "tab"
            hint: "Ctrl+T"
            onTriggered: root.app.newTab(root.browser ? root.browser.path : Ops.homePath, true)
        }
        FMenuItem {
            text: qsTr("Window")
            glyph: "open_in_new"
            hint: "Ctrl+N"
            onTriggered: root.app.newWindow()
        }
    }

    // ── a drive ──
    FMenu {
        id: driveMenu

        FMenuItem {
            visible: !!root.drive.mounted
            text: qsTr("Open in new tab")
            glyph: "tab"
            onTriggered: root.app.newTab(root.drive.path, false)
        }
        FMenuItem {
            visible: !root.drive.mounted
            text: qsTr("Mount")
            glyph: "power"
            onTriggered: Places.mount(root.drive.device)
        }
        FMenuItem {
            visible: !!root.drive.mounted && !!root.drive.device
            text: qsTr("Unmount")
            glyph: "eject"
            onTriggered: Places.unmount(root.drive.device)
        }
        FMenuItem {
            visible: !!root.drive.removable && !!root.drive.device
            text: qsTr("Safely remove")
            glyph: "usb_off"
            onTriggered: Places.eject(root.drive.device)
        }
        FMenuItem {
            visible: !!root.drive.mounted
            text: qsTr("Properties")
            glyph: "info"
            onTriggered: root.app.properties([root.drive.path])
        }
    }

    // ── the Trash ──
    FMenu {
        id: trashMenu

        FMenuItem {
            text: qsTr("Open in new tab")
            glyph: "tab"
            onTriggered: root.app.newTab(Ops.trashPath, false)
        }
        FMenuItem {
            text: qsTr("Empty Trash…")
            glyph: "delete_forever"
            danger: true
            enabled: !Ops.trashEmpty
            onTriggered: root.app.confirmEmptyTrash()
        }
    }
}
