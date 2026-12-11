import QtCore
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window
import Flamenco.Backend
import Flamenco.Files

// Flamenco Files: sidebar | tabs + the current folder, in the shell's look.
ApplicationWindow {
    id: win

    required property var startPaths
    required property string startSelect

    property var tabs: []
    property var current: null
    readonly property alias prefs: prefs
    readonly property alias dialogs: dialogs
    readonly property bool modalOpen: dialogs.anyOpen || propsDialog.visible || shortcutsDialog.visible

    title: current ? current.title + " — " + qsTr("Files") : qsTr("Files")
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: 560
    minimumHeight: 400
    visible: true
    // the app draws its own title bar (TitleBar.qml): no system one on KDE (KWin's
    // server-side title bar), GNOME, X11 or Qt's own fallback
    flags: Qt.Window | Qt.FramelessWindowHint
    // on floating desktops (KDE, GNOME…) the window gets rounded corners and an outline,
    // so its edges are transparent; tiling compositors draw corners and borders themselves
    readonly property bool framed: !Shell.tiling && visibility === Window.Windowed
    color: framed ? "transparent" : Theme.bg

    onWidthChanged: if (visibility === Window.Windowed) prefs.windowWidth = width
    onHeightChanged: if (visibility === Window.Windowed) prefs.windowHeight = height

    Settings {
        id: prefs
        category: "view"
        property string viewMode: "grid"
        property int gridSize: 72
        property int listSize: 28
        property bool showHidden: false
        property string sortKey: "name"
        property bool sortDescending: false
        property bool foldersFirst: true
        property bool thumbnails: true
        property bool singleClick: false
        property int sidebarWidth: 252
        property bool sidebarVisible: true
        property int windowWidth: 1180
        property int windowHeight: 760
    }

    Component.onCompleted: {
        for (const p of startPaths)
            newTab(p, tabs.length === 0);
        if (startSelect)
            current.navigate(current.path, startSelect);
    }

    // ── tabs ──
    Component {
        id: browserComp
        Browser {
            app: win
            anchors.fill: parent
        }
    }

    function newTab(path, focus) {
        const b = browserComp.createObject(tabHost, { startPath: path, visible: false });
        tabs = tabs.concat([b]);
        if (focus || !current)
            setCurrent(tabs.length - 1);
        return b;
    }
    function closeTab(i) {
        if (tabs.length <= 1)
            return win.close();
        const b = tabs[i];
        const list = tabs.slice();
        list.splice(i, 1);
        tabs = list;
        if (current === b)
            setCurrent(Math.min(i, tabs.length - 1));
        b.destroy();
    }
    function setCurrent(i) {
        const b = tabs[Math.max(0, Math.min(i, tabs.length - 1))];
        for (const t of tabs)
            t.visible = t === b;
        current = b;
        b.focusView();
    }
    function newWindow() {
        Ops.newWindow(current ? current.path : Ops.homePath);
    }

    // ── helpers the views use ──
    function toast(message, action, isError) {
        snackbar.show(message, action, isError);
    }
    function prettyPath(p) {
        if (!p)
            return "";
        const home = Ops.homePath;
        return p === home ? "~" : p.startsWith(home + "/") ? "~" + p.slice(home.length) : p;
    }
    function kindOf(mime) {
        return Ops.kindOf(mime);
    }
    function completePath(t) {
        return Ops.complete(t);
    }
    function formatDate(d, full) {
        if (!d || isNaN(d.getTime()))
            return "";
        const h24 = Shell.general.use24h !== false;
        const time = Qt.formatTime(d, h24 ? "HH:mm" : "h:mm AP");
        if (full)
            return Qt.formatDate(d, "d MMMM yyyy") + ", " + time;
        const now = new Date();
        const day = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const diff = (day - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000;
        if (diff === 0)
            return qsTr("Today, %1").arg(time);
        if (diff === 1)
            return qsTr("Yesterday, %1").arg(time);
        if (diff > 1 && diff < 7)
            return Qt.formatDate(d, "dddd") + ", " + time;
        if (d.getFullYear() === now.getFullYear())
            return Qt.formatDate(d, "d MMM");
        return Qt.formatDate(d, "d MMM yyyy");
    }
    function zoom(dir) {
        if (prefs.viewMode === "list") {
            const sizes = [20, 24, 28, 36, 48];
            const i = sizes.indexOf(prefs.listSize);
            prefs.listSize = sizes[Math.max(0, Math.min(sizes.length - 1, (i < 0 ? 2 : i) + dir))];
        } else {
            const sizes = [48, 56, 64, 72, 96, 128, 160, 192];
            const i = sizes.indexOf(prefs.gridSize);
            prefs.gridSize = sizes[Math.max(0, Math.min(sizes.length - 1, (i < 0 ? 3 : i) + dir))];
        }
    }
    function sortBy(key) {
        if (prefs.sortKey === key) {
            prefs.sortDescending = !prefs.sortDescending;
        } else {
            prefs.sortKey = key;
            // newest and biggest first is what people look for
            prefs.sortDescending = key === "modified" || key === "size";
        }
    }

    // ── menus ──
    function showItemMenu(b, pos) { menus.showItem(b, pos); }
    function showFolderMenu(b, path) { menus.showFolder(b, path); }
    function showViewMenu(b, anchor) { menus.showView(b, anchor); }
    function showNewMenu(anchor) { menus.showNew(anchor); }
    function showDriveMenu(d) { menus.showDrive(d); }
    function showTrashMenu() { menus.showTrash(); }
    function showShortcuts() { shortcutsDialog.open(); }
    function properties(paths) {
        if (paths.length > 0)
            propsDialog.show(paths);
    }

    // ── actions ──
    function selection() {
        return current ? current.model.selectedPaths() : [];
    }

    function promptNewFolder(b) {
        if (!b?.model.writable)
            return;
        dialogs.prompt({
            title: qsTr("New folder"),
            icon: "create_new_folder",
            text: Ops.uniqueName(b.path, qsTr("New folder")),
            confirm: qsTr("Create"),
            accept: name => {
                const err = Ops.newFolder(b.path, name);
                if (!err)
                    b.pendingSelect = b.path + "/" + name.trim();
                return err;
            }
        });
    }
    function promptNewFile(b) {
        if (!b?.model.writable)
            return;
        dialogs.prompt({
            title: qsTr("New file"),
            icon: "note_add",
            text: Ops.uniqueName(b.path, qsTr("New file.txt")),
            selectBase: true,
            confirm: qsTr("Create"),
            accept: name => Ops.newFile(b.path, name)
        });
    }
    function rename(b) {
        const paths = b.model.selectedPaths();
        if (paths.length !== 1 || !b.model.writable)
            return;
        const old = paths[0];
        const name = old.split("/").pop();
        dialogs.prompt({
            title: Ops.isDir(old) ? qsTr("Rename folder") : qsTr("Rename file"),
            icon: "edit",
            text: name,
            selectBase: !Ops.isDir(old),
            confirm: qsTr("Rename"),
            accept: newName => {
                const err = Ops.rename(old, newName);
                if (!err) {
                    // keep the renamed item selected once the folder updates
                    selectLater.target = b;
                    selectLater.path = Ops.parentOf(old) + "/" + newName.trim();
                    selectLater.restart();
                }
                return err;
            }
        });
    }
    Timer {
        id: selectLater
        property var target
        property string path
        interval: 350
        onTriggered: target?.model.selectPaths([path])
    }
    function promptCompress(b, paths) {
        const base = paths.length === 1 ? paths[0].split("/").pop() : b.title;
        dialogs.prompt({
            title: qsTr("Compress"),
            icon: "folder_zip",
            text: Ops.uniqueName(b.path, base + ".zip"),
            selectBase: true,
            confirm: qsTr("Create"),
            accept: name => {
                if (Ops.exists(b.path + "/" + name.trim()))
                    return qsTr("“%1” already exists").arg(name.trim());
                Ops.compress(paths, b.path + "/" + name.trim());
                return "";
            }
        });
    }
    function trashSelection() {
        const paths = selection();
        if (paths.length === 0)
            return;
        if (current.model.isTrash)
            confirmDelete(paths);
        else
            Ops.trash(paths);
    }
    function confirmDelete(paths) {
        if (paths.length === 0)
            return;
        dialogs.confirm({
            title: paths.length === 1 ? qsTr("Delete “%1” permanently?").arg(paths[0].split("/").pop()) : qsTr("Delete %1 items permanently?").arg(paths.length),
            message: qsTr("This can't be undone."),
            icon: "delete_forever",
            confirm: qsTr("Delete"),
            danger: true,
            accept: () => Ops.deletePermanently(paths)
        });
    }
    function confirmEmptyTrash() {
        dialogs.confirm({
            title: qsTr("Empty the Trash?"),
            message: qsTr("Everything in the Trash will be deleted permanently."),
            icon: "delete_sweep",
            confirm: qsTr("Empty Trash"),
            danger: true,
            accept: () => Ops.emptyTrash()
        });
    }

    Connections {
        target: Ops
        function onNotify(message, action) {
            win.toast(message, action, false);
        }
        function onFailed(message) {
            win.toast(message, "", true);
        }
    }
    Connections {
        target: Apps
        function onFailed(message) {
            win.toast(message, "", true);
        }
    }

    // ── layout ──
    Rectangle {
        id: frame
        anchors.fill: parent
        color: Theme.bg
        radius: win.framed ? Theme.rLg : 0
        border.width: win.framed ? 1 : 0
        border.color: win.active ? Theme.alpha(Theme.border, 0.9) : Theme.alpha(Theme.border, 0.5)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: win.framed ? 1 : 0
        spacing: 0

        TitleBar {
            Layout.fillWidth: true
            app: win
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Sidebar {
                id: sidebar
                app: win
                Layout.fillHeight: true
                Layout.preferredWidth: prefs.sidebarVisible ? prefs.sidebarWidth : 0
                visible: Layout.preferredWidth > 1
                clip: true
                Behavior on Layout.preferredWidth { enabled: !resizer.pressed; Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.emphasizedDecel } }
            }

            // drag to resize the sidebar
            MouseArea {
                id: resizer
                visible: prefs.sidebarVisible
                Layout.fillHeight: true
                Layout.preferredWidth: 6
                cursorShape: Qt.SplitHCursor
                property real startX
                property int startW
                onPressed: mouse => {
                    startX = mapToItem(null, mouse.x, 0).x;
                    startW = prefs.sidebarWidth;
                }
                onPositionChanged: mouse => {
                    if (pressed)
                        prefs.sidebarWidth = Math.max(190, Math.min(420, startW + mapToItem(null, mouse.x, 0).x - startX));
                }
            }

            // the page: a rounded surface, like the Settings app's page area
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: prefs.sidebarVisible ? 0 : 8
                Layout.rightMargin: 8
                Layout.bottomMargin: 8
                radius: Theme.rXl
                color: Theme.surface
                clip: true

                Item {
                    id: tabHost
                    anchors.fill: parent
                }
            }
        }
    }

    ResizeEdges {
        window: win
    }

    Jobs {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
    }

    Toast {
        id: snackbar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        width: Math.min(560, parent.width - 48)
        onActionClicked: if (Ops.canUndo) Ops.undo()
    }

    ContextMenu {
        id: menus
        app: win
    }
    Dialogs {
        id: dialogs
    }
    PropertiesDialog {
        id: propsDialog
        app: win
    }

    FDialog {
        id: shortcutsDialog
        title: qsTr("Keyboard shortcuts")
        icon: "keyboard"
        width: Math.min(win.width - 48, 560)

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 24
            rowSpacing: 8
            Repeater {
                model: [
                    ["Ctrl+L", qsTr("Type a path")], ["Ctrl+F", qsTr("Search")],
                    ["Ctrl+T / Ctrl+W", qsTr("New / close tab")], ["Ctrl+Tab", qsTr("Next tab")],
                    ["Alt+← / →", qsTr("Back / forward")], ["Alt+↑", qsTr("Parent folder")],
                    ["Ctrl+C / X / V", qsTr("Copy / cut / paste")], ["Ctrl+Z", qsTr("Undo")],
                    ["F2", qsTr("Rename")], ["Del / Shift+Del", qsTr("Trash / delete")],
                    ["Ctrl+Shift+N", qsTr("New folder")], ["Ctrl+H", qsTr("Hidden files")],
                    ["Ctrl+1 / 2", qsTr("Grid / list")], ["Ctrl+ + / −", qsTr("Zoom")],
                    ["Alt+Enter", qsTr("Properties")], ["F4", qsTr("Terminal here")],
                    ["Ctrl+D", qsTr("Bookmark")], ["F9", qsTr("Sidebar")]
                ]
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        implicitWidth: keyText.implicitWidth + 14
                        implicitHeight: 26
                        radius: Theme.rXs
                        color: Theme.surfaceHighest
                        FText {
                            id: keyText
                            anchors.centerIn: parent
                            text: modelData[0]
                            mono: true
                            font.pixelSize: Theme.fsXs
                        }
                    }
                    FText {
                        Layout.fillWidth: true
                        text: modelData[1]
                        font.pixelSize: Theme.fsSm
                        elide: Text.ElideRight
                    }
                }
            }
        }

        actions: [
            FButton {
                text: qsTr("Close")
                onClicked: shortcutsDialog.close()
            }
        ]
    }

    // ── shortcuts ──
    component Key: Shortcut {
        enabled: !win.modalOpen && win.current !== null
        context: Qt.WindowShortcut
    }

    Key { sequences: ["Ctrl+T"]; onActivated: win.newTab(win.current.path, true) }
    Key { sequences: ["Ctrl+N"]; onActivated: win.newWindow() }
    Key { sequences: [StandardKey.Close]; onActivated: win.closeTab(win.tabs.indexOf(win.current)) }
    Key { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: win.setCurrent((win.tabs.indexOf(win.current) + 1) % win.tabs.length) }
    Key { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; onActivated: win.setCurrent((win.tabs.indexOf(win.current) - 1 + win.tabs.length) % win.tabs.length) }
    Repeater {
        model: 9
        Item {
            required property int index
            Key { sequence: "Alt+" + (index + 1); onActivated: win.setCurrent(index) }
        }
    }
    Key { sequences: ["Ctrl+L", "F6"]; onActivated: win.current.editPath() }
    Key { sequences: [StandardKey.Find]; onActivated: win.current.openSearch() }
    Key { sequences: ["Ctrl+H"]; onActivated: prefs.showHidden = !prefs.showHidden }
    Key { sequences: [StandardKey.SelectAll]; onActivated: win.current.model.selectAll() }
    Key { sequences: ["Ctrl+Shift+I"]; onActivated: win.current.model.invertSelection() }
    Key { sequences: [StandardKey.Copy]; onActivated: { const s = win.selection(); if (s.length) Ops.copyToClipboard(s, false); } }
    Key { sequences: [StandardKey.Cut]; onActivated: { const s = win.selection(); if (s.length && !win.current.model.isTrash) Ops.copyToClipboard(s, true); } }
    Key { sequences: ["Ctrl+Shift+C"]; onActivated: Ops.copyText(win.selection().length ? win.selection().join("\n") : win.current.path) }
    Key { sequences: [StandardKey.Paste]; onActivated: if (win.current.model.writable) Ops.paste(win.current.path) }
    Key { sequences: [StandardKey.Undo]; onActivated: Ops.canUndo ? Ops.undo() : win.toast(qsTr("Nothing to undo"), "", false) }
    Key { sequences: ["Del"]; onActivated: win.trashSelection() }
    Key { sequences: ["Shift+Del"]; onActivated: win.confirmDelete(win.selection()) }
    Key { sequences: ["F2"]; onActivated: win.rename(win.current) }
    Key { sequences: ["Ctrl+Shift+N"]; onActivated: win.promptNewFolder(win.current) }
    Key { sequences: ["Alt+Left", "Backspace", StandardKey.Back]; onActivated: win.current.back() }
    Key { sequences: ["Alt+Right", StandardKey.Forward]; onActivated: win.current.forward() }
    Key { sequences: ["Alt+Up"]; onActivated: win.current.up() }
    Key { sequences: ["Alt+Home"]; onActivated: win.current.navigate(Ops.homePath) }
    Key { sequences: ["F5", "Ctrl+R"]; onActivated: win.current.model.reload() }
    Key { sequences: ["Ctrl+1"]; onActivated: prefs.viewMode = "grid" }
    Key { sequences: ["Ctrl+2"]; onActivated: prefs.viewMode = "list" }
    Key { sequences: ["Ctrl+=", "Ctrl++", StandardKey.ZoomIn]; onActivated: win.zoom(1) }
    Key { sequences: ["Ctrl+-", StandardKey.ZoomOut]; onActivated: win.zoom(-1) }
    Key { sequences: ["Ctrl+0"]; onActivated: prefs.viewMode === "list" ? prefs.listSize = 28 : prefs.gridSize = 72 }
    Key { sequences: ["Alt+Return", "Alt+Enter"]; onActivated: win.properties(win.selection().length ? win.selection() : [win.current.path]) }
    Key { sequences: ["F4", "Ctrl+Alt+T"]; onActivated: Ops.openTerminal(win.current.path, Shell.general.terminal) }
    Key { sequences: ["Ctrl+D"]; onActivated: Places.isBookmarked(win.current.path) ? Places.removeBookmark(win.current.path) : Places.addBookmark(win.current.path) }
    Key { sequences: ["F9"]; onActivated: prefs.sidebarVisible = !prefs.sidebarVisible }
    Key { sequences: [StandardKey.FullScreen, "F11"]; onActivated: win.visibility === Window.FullScreen ? win.showNormal() : win.showFullScreen() }
    Key { sequences: ["Ctrl+?", "Ctrl+/", "F1"]; onActivated: win.showShortcuts() }
    Key { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
}
