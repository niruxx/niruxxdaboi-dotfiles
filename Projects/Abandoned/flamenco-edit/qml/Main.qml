import QtCore
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Window
import Flamenco.Backend
import Flamenco.Edit

// Flamenco Edit: folder sidebar | tabs + the document, in the shell's look.
ApplicationWindow {
    id: win

    required property var startFiles
    required property bool restoreSession

    property var tabs: []
    property var current: null
    // the folder the sidebar shows when one was opened on purpose
    property string pinnedFolder: ""
    readonly property alias prefs: prefs
    readonly property alias dialogs: dialogs
    readonly property bool modalOpen: dialogs.anyOpen || prefsDialog.visible || shortcutsDialog.visible || languagePicker.visible
    readonly property string treeFolder: pinnedFolder || (current && !current.document.untitled ? current.document.folder : "") || App.homePath
    property bool closingForReal: false

    title: current ? (current.document.modified ? "• " : "") + current.title + " — " + qsTr("Edit") : qsTr("Edit")
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: 520
    minimumHeight: 360
    visible: true
    // the app draws its own title bar (TitleBar.qml), like Flamenco Files
    flags: Qt.Window | Qt.FramelessWindowHint
    // floating desktops get rounded corners and an outline; tiling compositors draw their own
    readonly property bool framed: !Shell.tiling && visibility === Window.Windowed
    color: framed ? "transparent" : Theme.bg

    onWidthChanged: if (visibility === Window.Windowed) prefs.windowWidth = width
    onHeightChanged: if (visibility === Window.Windowed) prefs.windowHeight = height

    Settings {
        id: prefs
        category: "editor"
        property int fontSize: 14
        property bool wrap: true
        property bool lineNumbers: true
        property bool highlightLine: true
        property bool autoClose: true
        property bool autoIndent: true
        property bool trimOnSave: false
        property int tabWidth: 4
        property bool insertSpaces: true
        property bool sidebarVisible: false
        property int sidebarWidth: 260
        property bool showHidden: false
        property int windowWidth: 1080
        property int windowHeight: 720
    }

    Component.onCompleted: {
        let files = startFiles;
        if (files.length === 0 && restoreSession)
            files = App.session();
        for (const f of files)
            openFile(f, false);
        if (tabs.length > 0)
            setCurrent(startFiles.length > 0 ? tabs.length - 1 : Math.min(App.sessionCurrent(), tabs.length - 1));
    }

    // a second `flamenco-edit` launch sends its files here
    Connections {
        target: App
        function onOpenRequested(paths) {
            if (paths.length === 0)
                win.newDocument();
            for (const p of paths)
                win.openFile(p, true);
            win.raise();
            win.requestActivate();
        }
    }

    onClosing: close => {
        if (closingForReal)
            return saveSession();
        const dirty = tabs.filter(t => t.document.modified);
        if (dirty.length === 0)
            return saveSession();
        close.accepted = false;
        resolveUnsaved(dirty, () => {
            closingForReal = true;
            win.close();
        });
    }

    function saveSession() {
        const paths = tabs.filter(t => !t.document.untitled).map(t => t.document.path);
        App.saveSession(paths, Math.max(0, tabs.filter(t => !t.document.untitled).indexOf(current)));
    }

    // ── tabs ──
    Component {
        id: editorComp
        Editor {
            app: win
            anchors.fill: parent
        }
    }

    function nextUntitled() {
        let n = 1;
        while (tabs.some(t => t.untitledNumber === n))
            n++;
        return n;
    }

    function addTab(ed, focus) {
        tabs = tabs.concat([ed]);
        if (focus || !current)
            setCurrent(tabs.length - 1);
        return ed;
    }

    function newDocument() {
        const ed = editorComp.createObject(tabHost, { untitledNumber: nextUntitled(), visible: false });
        return addTab(ed, true);
    }

    function openFile(path, focus) {
        if (!path)
            return null;
        if (App.isDir(path)) {
            pinnedFolder = path;
            prefs.sidebarVisible = true;
            return null;
        }
        const open = tabs.find(t => t.document.path === path);
        if (open) {
            if (focus !== false)
                setCurrent(tabs.indexOf(open));
            return open;
        }
        // a lone untouched "Untitled" gives its place to the file
        const blank = tabs.length === 1 && tabs[0].document.untitled && !tabs[0].document.modified && tabs[0].edit.length === 0 ? tabs[0] : null;
        const ed = editorComp.createObject(tabHost, { visible: false });
        const err = ed.load(path);
        if (err) {
            ed.destroy();
            toast(err, "", true);
            return null;
        }
        App.addRecent(path);
        addTab(ed, focus !== false);
        if (blank)
            closeTab(tabs.indexOf(blank), true);
        return ed;
    }

    function closeTab(i, force) {
        const ed = tabs[i];
        if (!ed)
            return;
        if (!force && ed.document.modified) {
            setCurrent(i);
            resolveUnsaved([ed], () => closeTab(tabs.indexOf(ed), true));
            return;
        }
        const list = tabs.slice();
        list.splice(i, 1);
        tabs = list;
        if (current === ed) {
            current = null;
            if (tabs.length > 0)
                setCurrent(Math.min(i, tabs.length - 1));
        }
        ed.destroy();
    }

    function closeOthers(keep) {
        const others = tabs.filter(t => t !== keep);
        resolveUnsaved(others.filter(t => t.document.modified), () => {
            for (const t of others)
                closeTab(tabs.indexOf(t), true);
        });
    }

    function setCurrent(i) {
        const ed = tabs[Math.max(0, Math.min(i, tabs.length - 1))];
        if (!ed)
            return;
        for (const t of tabs)
            t.visible = t === ed;
        current = ed;
        ed.focusEditor();
    }

    function moveTab(from, to) {
        if (from === to || to < 0 || to >= tabs.length)
            return;
        const list = tabs.slice();
        const [t] = list.splice(from, 1);
        list.splice(to, 0, t);
        tabs = list;
    }

    // ── saving ──
    // Each unsaved document in turn: save, don't save, or cancel the whole thing.
    function resolveUnsaved(list, done) {
        if (list.length === 0)
            return done();
        const ed = list[0];
        setCurrent(tabs.indexOf(ed));
        dialogs.unsaved({
            name: ed.title,
            more: list.length - 1,
            save: () => save(ed, ok => {
                if (ok)
                    resolveUnsaved(list.slice(1), done);
            }),
            discard: () => resolveUnsaved(list.slice(1), done)
        });
    }

    // then(ok) runs once the file is written (or the save was cancelled)
    function save(ed, then) {
        ed = ed ?? current;
        if (!ed)
            return;
        if (ed.document.untitled)
            return saveAs(ed, then);
        if (prefs.trimOnSave)
            ed.document.trimTrailingSpace();
        const err = ed.document.save();
        if (err) {
            toast(err, "", true);
            then?.(false);
        } else {
            App.addRecent(ed.document.path);
            then?.(true);
        }
    }

    function saveAs(ed, then) {
        ed = ed ?? current;
        if (!ed)
            return;
        saveDialog.editor = ed;
        saveDialog.then = then ?? null;
        saveDialog.currentFolder = App.toUrl(ed.document.untitled ? treeFolder : ed.document.folder);
        saveDialog.selectedFile = App.toUrl((ed.document.untitled ? treeFolder : ed.document.folder) + "/" + (ed.document.untitled ? qsTr("Untitled.txt") : ed.document.title));
        saveDialog.open();
    }

    function saveAll() {
        for (const t of tabs)
            if (t.document.modified && !t.document.untitled)
                save(t);
    }

    function openDialog() {
        openFileDialog.currentFolder = App.toUrl(current && !current.document.untitled ? current.document.folder : treeFolder);
        openFileDialog.open();
    }

    // ── helpers the views use ──
    function toast(message, action, isError, onAction) {
        snackbar.onAction = onAction ?? null;
        snackbar.show(message, action, isError);
    }
    function showLanguagePicker() {
        if (current)
            languagePicker.show(current.document);
    }
    function showShortcuts() {
        shortcutsDialog.open();
    }
    function showPreferences() {
        prefsDialog.open();
    }
    function goToLine() {
        if (!current)
            return;
        const ed = current;
        dialogs.prompt({
            title: qsTr("Go to line"),
            icon: "move_down",
            text: String(ed.line),
            hint: qsTr("Line 1 – %1, or line:column").arg(ed.document.lineCount),
            confirm: qsTr("Go"),
            accept: t => {
                const m = t.trim().match(/^(\d+)(?:[:,](\d+))?$/);
                if (!m)
                    return qsTr("Type a line number");
                ed.goTo(parseInt(m[1]), m[2] ? parseInt(m[2]) : 1);
                return "";
            }
        });
    }
    function zoom(dir) {
        prefs.fontSize = dir === 0 ? 14 : Math.max(8, Math.min(40, prefs.fontSize + dir));
    }

    FileDialog {
        id: openFileDialog
        title: qsTr("Open files")
        fileMode: FileDialog.OpenFiles
        onAccepted: {
            for (const u of selectedFiles)
                win.openFile(App.toLocalPath(u), true);
        }
    }
    FileDialog {
        id: saveDialog
        property var editor: null
        property var then: null
        title: qsTr("Save as")
        fileMode: FileDialog.SaveFile
        onAccepted: {
            const ed = editor;
            const path = App.toLocalPath(selectedFile);
            if (win.prefs.trimOnSave)
                ed.document.trimTrailingSpace();
            const err = ed.document.saveAs(path);
            if (err) {
                win.toast(err, "", true);
                then?.(false);
            } else {
                App.addRecent(path);
                // another tab had that file open: it's this one now
                const dup = win.tabs.find(t => t !== ed && t.document.path === path);
                if (dup)
                    win.closeTab(win.tabs.indexOf(dup), true);
                then?.(true);
            }
        }
        onRejected: then?.(false)
    }
    FolderDialog {
        id: folderDialog
        title: qsTr("Open folder")
        onAccepted: {
            win.pinnedFolder = App.toLocalPath(selectedFolder);
            win.prefs.sidebarVisible = true;
        }
    }
    function openFolderDialog() {
        folderDialog.currentFolder = App.toUrl(treeFolder);
        folderDialog.open();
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
                        prefs.sidebarWidth = Math.max(180, Math.min(480, startW + mapToItem(null, mouse.x, 0).x - startX));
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

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    Item {
                        id: tabHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Welcome {
                            anchors.fill: parent
                            app: win
                            visible: win.tabs.length === 0
                        }
                    }

                    StatusBar {
                        Layout.fillWidth: true
                        app: win
                        editor: win.current
                        visible: win.current !== null
                    }
                }
            }
        }
    }

    ResizeEdges {
        window: win
    }

    Toast {
        id: snackbar
        property var onAction: null
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 64
        width: Math.min(560, parent.width - 48)
        onActionClicked: onAction?.()
    }

    Dialogs {
        id: dialogs
    }
    LanguagePicker {
        id: languagePicker
    }
    PreferencesDialog {
        id: prefsDialog
        app: win
    }

    FDialog {
        id: shortcutsDialog
        title: qsTr("Keyboard shortcuts")
        icon: "keyboard"
        width: Math.min(win.width - 48, 620)

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 24
            rowSpacing: 8
            Repeater {
                model: [
                    ["Ctrl+N / Ctrl+O", qsTr("New / open")], ["Ctrl+S / Ctrl+Shift+S", qsTr("Save / save as")],
                    ["Ctrl+W", qsTr("Close tab")], ["Ctrl+Tab", qsTr("Next tab")],
                    ["Ctrl+F / Ctrl+H", qsTr("Find / replace")], ["F3 / Shift+F3", qsTr("Next / previous match")],
                    ["Ctrl+L", qsTr("Go to line")], ["Ctrl+/", qsTr("Toggle comment")],
                    ["Ctrl+D", qsTr("Duplicate line")], ["Ctrl+Shift+K", qsTr("Delete line")],
                    ["Alt+↑ / ↓", qsTr("Move line")], ["Tab / Shift+Tab", qsTr("Indent / outdent")],
                    ["Ctrl+ + / −", qsTr("Zoom")], ["Alt+Z", qsTr("Wrap lines")],
                    ["F9", qsTr("Sidebar")], ["Ctrl+Shift+N", qsTr("New window")],
                    ["Ctrl+,", qsTr("Preferences")], ["F11", qsTr("Full screen")]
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
        enabled: !win.modalOpen
        context: Qt.WindowShortcut
    }
    component DocKey: Key {
        enabled: !win.modalOpen && win.current !== null
    }

    Key { sequences: [StandardKey.New]; onActivated: win.newDocument() }
    Key { sequences: [StandardKey.Open]; onActivated: win.openDialog() }
    Key { sequences: ["Ctrl+Shift+N"]; onActivated: App.newWindow() }
    DocKey { sequences: [StandardKey.Save]; onActivated: win.save(win.current) }
    DocKey { sequences: ["Ctrl+Shift+S"]; onActivated: win.saveAs(win.current) }
    DocKey { sequences: ["Ctrl+Alt+S"]; onActivated: win.saveAll() }
    DocKey { sequences: [StandardKey.Close]; onActivated: win.closeTab(win.tabs.indexOf(win.current)) }
    DocKey { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: win.setCurrent((win.tabs.indexOf(win.current) + 1) % win.tabs.length) }
    DocKey { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; onActivated: win.setCurrent((win.tabs.indexOf(win.current) - 1 + win.tabs.length) % win.tabs.length) }
    Repeater {
        model: 9
        Item {
            required property int index
            DocKey { sequence: "Alt+" + (index + 1); onActivated: win.setCurrent(index) }
        }
    }
    DocKey { sequences: [StandardKey.Find]; onActivated: win.current.openFind(false) }
    DocKey { sequences: [StandardKey.Replace, "Ctrl+H"]; onActivated: win.current.openFind(true) }
    DocKey { sequences: [StandardKey.FindNext, "F3"]; onActivated: win.current.findNext(false) }
    DocKey { sequences: [StandardKey.FindPrevious, "Shift+F3"]; onActivated: win.current.findNext(true) }
    DocKey { sequences: ["Ctrl+L", "Ctrl+G"]; onActivated: win.goToLine() }
    DocKey { sequences: ["Ctrl+/"]; onActivated: win.current.toggleComment() }
    DocKey { sequences: ["Ctrl+D"]; onActivated: win.current.duplicateLines() }
    DocKey { sequences: ["Ctrl+Shift+K"]; onActivated: win.current.deleteLines() }
    DocKey { sequences: ["Alt+Up"]; onActivated: win.current.moveLines(-1) }
    DocKey { sequences: ["Alt+Down"]; onActivated: win.current.moveLines(1) }
    DocKey { sequences: ["Ctrl+U"]; onActivated: win.current.changeCase("upper") }
    DocKey { sequences: ["Ctrl+Shift+U"]; onActivated: win.current.changeCase("lower") }
    Key { sequences: ["Ctrl+=", "Ctrl++", StandardKey.ZoomIn]; onActivated: win.zoom(1) }
    Key { sequences: ["Ctrl+-", StandardKey.ZoomOut]; onActivated: win.zoom(-1) }
    Key { sequences: ["Ctrl+0"]; onActivated: win.zoom(0) }
    Key { sequences: ["Alt+Z"]; onActivated: prefs.wrap = !prefs.wrap }
    Key { sequences: ["F9", "Ctrl+B"]; onActivated: prefs.sidebarVisible = !prefs.sidebarVisible }
    Key { sequences: ["Ctrl+,"]; onActivated: win.showPreferences() }
    Key { sequences: [StandardKey.FullScreen, "F11"]; onActivated: win.visibility === Window.FullScreen ? win.showNormal() : win.showFullScreen() }
    Key { sequences: ["Ctrl+?", "F1"]; onActivated: win.showShortcuts() }
    Key { sequences: [StandardKey.Quit]; onActivated: win.close() }
}
