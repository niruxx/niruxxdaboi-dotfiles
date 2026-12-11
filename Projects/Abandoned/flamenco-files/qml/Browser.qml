import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Files

// One tab: a folder, its history, the toolbar, the files and the status bar.
FocusScope {
    id: root

    required property var app
    property string startPath: Ops.homePath

    readonly property alias model: folder
    readonly property string path: folder.path
    readonly property string title: folder.isTrash ? qsTr("Trash") : path === Ops.homePath ? qsTr("Home") : path === "/" ? qsTr("File system") : path.split("/").pop()
    readonly property string icon: folder.isTrash ? "delete" : Places.iconFor(path) || "folder"
    readonly property var view: viewLoader.item
    readonly property bool searchingTree: folder.recursive && folder.filter !== ""

    property var history: []
    property int historyIndex: -1
    property int currentIndex: -1
    property bool keyboardActive: false
    property bool dragging: false
    property bool searchOpen: false
    property string pendingSelect: ""
    property int pendingReplace: -1
    property string typeAhead: ""

    FolderModel {
        id: folder
        showHidden: root.app.prefs.showHidden
        sortKey: root.app.prefs.sortKey
        sortDescending: root.app.prefs.sortDescending
        foldersFirst: root.app.prefs.foldersFirst
        onLoaded: {
            root.currentIndex = -1;
            if (root.view)
                root.view.positionViewAtBeginning();
            if (root.pendingSelect) {
                const i = indexOf(root.pendingSelect);
                if (i >= 0) {
                    select(i, "replace");
                    root.currentIndex = i;
                    Qt.callLater(() => root.view?.positionViewAtIndex(i, GridView.Center));
                }
                root.pendingSelect = "";
            }
        }
    }

    Component.onCompleted: navigate(startPath)

    // ── navigation ──
    function navigate(p, select) {
        if (!p)
            return;
        if (!Ops.isDir(p)) {
            app.toast(qsTr("Can't open %1").arg(p), "", true);
            return;
        }
        pendingSelect = select ?? "";
        if (p === folder.path) {
            if (pendingSelect)
                folder.onLoaded();
            return;
        }
        // leaving a folder ends its search
        closeSearch();
        const h = history.slice(0, historyIndex + 1);
        h.push(p);
        history = h.slice(-100);
        historyIndex = history.length - 1;
        folder.path = p;
    }
    readonly property bool canBack: historyIndex > 0
    readonly property bool canForward: historyIndex < history.length - 1
    function back() {
        if (!canBack)
            return;
        const from = folder.path;
        historyIndex--;
        closeSearch();
        pendingSelect = from;
        folder.path = history[historyIndex];
    }
    function forward() {
        if (!canForward)
            return;
        historyIndex++;
        closeSearch();
        folder.path = history[historyIndex];
    }
    function up() {
        const parent = Ops.parentOf(folder.path);
        if (parent)
            navigate(parent, folder.path);
    }

    function editPath() {
        if (searchOpen)
            closeSearch();
        pathBar.edit();
    }

    function focusView() {
        viewArea.forceActiveFocus();
    }

    function openSearch() {
        searchOpen = true;
        searchField.focusInput();
    }
    function closeSearch() {
        if (!searchOpen && folder.filter === "")
            return;
        searchOpen = false;
        searchField.text = "";
        folder.filter = "";
    }

    // ── items ──
    function itemPressed(i, mouse) {
        focusView();
        keyboardActive = false;
        pendingReplace = -1;
        const ctrl = mouse.modifiers & Qt.ControlModifier;
        const shift = mouse.modifiers & Qt.ShiftModifier;
        if (mouse.button === Qt.RightButton) {
            if (!folder.isSelected(i))
                folder.select(i, "replace");
            currentIndex = i;
            app.showItemMenu(root);
            return;
        }
        if (mouse.button !== Qt.LeftButton)
            return;
        if (shift)
            folder.select(i, "range");
        else if (ctrl)
            folder.select(i, "toggle");
        else if (!folder.isSelected(i))
            folder.select(i, "replace");
        else
            pendingReplace = i;  // maybe the start of dragging the whole selection
        currentIndex = i;
    }

    function itemReleased(i, mouse) {
        if (mouse.button !== Qt.LeftButton)
            return;
        const plain = !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier));
        if (pendingReplace === i && plain)
            folder.select(i, "replace");
        pendingReplace = -1;
        if (app.prefs.singleClick && plain)
            activate(i);
    }

    function activate(i) {
        const e = folder.get(i);
        if (!e.path)
            return;
        if (e.isDir)
            navigate(e.path);
        else if (folder.isTrash)
            app.toast(qsTr("Restore “%1” to open it").arg(e.name), "", false);
        else
            Ops.open(e.path);
    }

    // Enter: open everything selected (folders: the first here, the rest in new tabs)
    function openSelection() {
        const paths = folder.selectedPaths();
        if (paths.length === 0 && currentIndex >= 0)
            return activate(currentIndex);
        let navigated = false;
        for (const p of paths) {
            if (Ops.isDir(p)) {
                if (!navigated && paths.length === 1) {
                    navigate(p);
                    navigated = true;
                } else {
                    app.newTab(p, false);
                }
            } else if (!folder.isTrash) {
                Ops.open(p);
            }
        }
    }

    function handleDrop(drop, destDir) {
        const paths = Ops.urlsToPaths(drop.urls).filter(p => p !== destDir);
        if (paths.length === 0 || folder.isTrash && destDir === folder.path)
            return;
        if (destDir === Ops.trashPath) {
            Ops.trash(paths);
            drop.accept(Qt.MoveAction);
            return;
        }
        const copy = drop.proposedAction === Qt.CopyAction;
        Ops.drop(paths, destDir, copy);
        drop.accept(copy ? Qt.CopyAction : Qt.MoveAction);
    }

    // ── keyboard ──
    function moveCurrent(delta, mods) {
        const n = folder.count;
        if (n === 0)
            return;
        let i = currentIndex < 0 ? (delta > 0 ? 0 : n - 1) : Math.max(0, Math.min(n - 1, currentIndex + delta));
        keyboardActive = true;
        currentIndex = i;
        if (mods & Qt.ShiftModifier)
            folder.select(i, "range");
        else if (!(mods & Qt.ControlModifier))
            folder.select(i, "replace");
        view.positionViewAtIndex(i, GridView.Contain);
    }

    Timer {
        id: typeAheadReset
        interval: 900
        onTriggered: root.typeAhead = ""
    }

    // ── layout ──
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // toolbar
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            spacing: 4

            FIconButton {
                icon: "arrow_back"
                disabled: !root.canBack
                tooltip: qsTr("Back (Alt+Left)")
                onClicked: root.back()
            }
            FIconButton {
                icon: "arrow_forward"
                disabled: !root.canForward
                tooltip: qsTr("Forward (Alt+Right)")
                onClicked: root.forward()
            }
            FIconButton {
                icon: "arrow_upward"
                disabled: root.path === "/"
                tooltip: qsTr("Parent folder (Alt+Up)")
                onClicked: root.up()
            }

            PathBar {
                id: pathBar
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                browser: root
                visible: !root.searchOpen
            }

            // search: grows out of the bar
            FTextField {
                id: searchField
                visible: root.searchOpen
                Layout.fillWidth: true
                Layout.leftMargin: 6
                implicitHeight: 40
                radius: 20
                icon: "search"
                clearable: true
                placeholder: folder.recursive ? qsTr("Search in %1 and its subfolders").arg(root.title) : qsTr("Filter %1").arg(root.title)
                onEdited: text => folder.filter = text
                onAccepted: root.focusView()
                onKeyPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        root.closeSearch();
                        root.focusView();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Down) {
                        root.focusView();
                        root.moveCurrent(1, 0);
                        event.accepted = true;
                    }
                }
            }
            Rectangle {
                visible: root.searchOpen
                Layout.rightMargin: 6
                implicitHeight: 40
                implicitWidth: subRow.implicitWidth + 24
                radius: folder.recursive ? Theme.rMd : 20
                color: folder.recursive ? Theme.accent : "transparent"
                border.width: folder.recursive ? 0 : 1
                border.color: Theme.border
                Behavior on color { CAnim {} }
                Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }
                Row {
                    id: subRow
                    anchors.centerIn: parent
                    spacing: 6
                    FIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: folder.recursive ? "check" : "account_tree"
                        size: 18
                        color: folder.recursive ? Theme.textOnAccent : Theme.text
                    }
                    FText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Subfolders")
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.fsSm
                        color: folder.recursive ? Theme.textOnAccent : Theme.text
                    }
                }
                StateLayer {
                    tint: folder.recursive ? Theme.textOnAccent : Theme.text
                    onClicked: folder.recursive = !folder.recursive
                }
            }

            FIconButton {
                icon: root.searchOpen ? "close" : "search"
                active: root.searchOpen
                tooltip: root.searchOpen ? qsTr("Close search (Esc)") : qsTr("Search (Ctrl+F)")
                onClicked: root.searchOpen ? root.closeSearch() : root.openSearch()
            }
            FSegmented {
                Layout.leftMargin: 4
                implicitHeight: 38
                segmentWidth: 46
                options: [{ value: "grid", icon: "grid_view" }, { value: "list", icon: "view_list" }]
                current: root.app.prefs.viewMode
                onSelected: v => root.app.prefs.viewMode = v
            }
            FIconButton {
                id: moreButton
                icon: "more_vert"
                tooltip: qsTr("View options")
                onClicked: root.app.showViewMenu(root, moreButton)
            }
        }

        // trash banner
        Rectangle {
            visible: folder.isTrash && folder.count > 0
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.bottomMargin: 8
            implicitHeight: 52
            radius: Theme.rLg
            color: Theme.alpha(Theme.error, 0.12)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 8
                spacing: 12
                FIcon {
                    icon: "delete"
                    color: Theme.error
                    fill: 1
                }
                FText {
                    Layout.fillWidth: true
                    text: qsTr("Items in the Trash can be restored until you empty it.")
                    elide: Text.ElideRight
                }
                FButton {
                    text: qsTr("Empty Trash")
                    icon: "delete_forever"
                    variant: "danger"
                    implicitHeight: 36
                    onClicked: root.app.confirmEmptyTrash()
                }
            }
        }

        // ── the files ──
        FocusScope {
            id: viewArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            activeFocusOnTab: true

            Keys.onPressed: event => {
                const mods = event.modifiers;
                const d = root.view ? root.view.step(event.key) : 0;
                if (d !== 0 && !(mods & Qt.AltModifier)) {
                    root.moveCurrent(d, mods);
                } else if (event.key === Qt.Key_Home) {
                    root.moveCurrent(-folder.count, mods);
                } else if (event.key === Qt.Key_End) {
                    root.moveCurrent(folder.count, mods);
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.openSelection();
                } else if (event.key === Qt.Key_Space && root.currentIndex >= 0 && (mods & Qt.ControlModifier)) {
                    folder.select(root.currentIndex, "toggle");
                } else if (event.key === Qt.Key_Escape) {
                    if (root.searchOpen)
                        root.closeSearch();
                    else
                        folder.clearSelection();
                } else if (event.text.length === 1 && event.text >= " " && !(mods & (Qt.ControlModifier | Qt.AltModifier))) {
                    // type to jump to a name
                    root.typeAhead += event.text;
                    typeAheadReset.restart();
                    const i = folder.indexOfPrefix(root.typeAhead, root.typeAhead.length === 1 ? root.currentIndex + 1 : Math.max(0, root.currentIndex));
                    if (i >= 0) {
                        root.keyboardActive = true;
                        root.currentIndex = i;
                        folder.select(i, "replace");
                        root.view.positionViewAtIndex(i, GridView.Contain);
                    }
                } else {
                    return;
                }
                event.accepted = true;
            }

            // dropping onto the empty space: into this folder
            DropArea {
                id: folderDrop
                anchors.fill: parent
                keys: ["text/uri-list"]
                enabled: folder.writable
                onEntered: drag => {
                    // dragging within this folder does nothing
                    drag.accept(drag.proposedAction);
                }
                onDropped: drop => {
                    if (!root.dragging)
                        root.handleDrop(drop, folder.path);
                }
            }

            // rubber band selection on the empty space
            MouseArea {
                id: band
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point start
                property var base: []
                property bool active: false
                property real lastY: 0

                function contentPoint(x, y) {
                    return Qt.point(x + root.view.contentX, y + root.view.contentY);
                }
                function update(x, y) {
                    lastY = y;
                    const p = contentPoint(x, Math.max(-root.view.contentY, Math.min(height, y)));
                    const r = Qt.rect(Math.min(start.x, p.x), Math.min(start.y, p.y), Math.abs(p.x - start.x), Math.abs(p.y - start.y));
                    bandRect.r = r;
                    const rows = root.view.indexesIn(r);
                    if (base.length > 0) {
                        folder.selectPaths(base);
                        folder.selectRows(rows, true);
                    } else {
                        folder.selectRows(rows, false);
                    }
                }

                onPressed: mouse => {
                    root.focusView();
                    root.keyboardActive = false;
                    if (mouse.button === Qt.RightButton) {
                        folder.clearSelection();
                        root.app.showFolderMenu(root, folder.path);
                        return;
                    }
                    const add = mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier);
                    base = add ? folder.selectedPaths() : [];
                    if (!add)
                        folder.clearSelection();
                    start = contentPoint(mouse.x, mouse.y);
                    active = false;
                }
                onPositionChanged: mouse => {
                    if (!pressed || !(mouse.buttons & Qt.LeftButton))
                        return;
                    const p = contentPoint(mouse.x, mouse.y);
                    if (!active && Math.hypot(p.x - start.x, p.y - start.y) > 6)
                        active = true;
                    if (active)
                        update(mouse.x, mouse.y);
                }
                onReleased: active = false
                onCanceled: active = false

                // scroll while the band is held past the top or bottom edge
                Timer {
                    interval: 16
                    repeat: true
                    running: band.active && (band.lastY < 24 || band.lastY > band.height - 24)
                    onTriggered: {
                        const v = root.view;
                        const speed = band.lastY < 24 ? -(24 - band.lastY) : band.lastY - band.height + 24;
                        const maxY = v.originY + v.contentHeight + v.bottomMargin - v.height;
                        v.contentY = Math.max(v.originY - v.topMargin, Math.min(maxY, v.contentY + speed * 0.6));
                        band.update(band.mouseX, band.lastY);
                    }
                }
            }

            Loader {
                id: viewLoader
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 4
                sourceComponent: root.app.prefs.viewMode === "list" ? listComp : gridComp
                opacity: folder.error === "" ? 1 : 0
            }
            Component {
                id: gridComp
                FileGrid {
                    browser: root
                    iconSize: root.app.prefs.gridSize
                }
            }
            Component {
                id: listComp
                FileList {
                    browser: root
                    iconSize: root.app.prefs.listSize
                }
            }

            // the rubber band itself
            Rectangle {
                id: bandRect
                property rect r
                visible: band.active
                x: viewLoader.x + r.x - (root.view?.contentX ?? 0)
                y: viewLoader.y + r.y - (root.view?.contentY ?? 0)
                width: r.width
                height: r.height
                radius: Theme.rSm
                color: Theme.alpha(Theme.accent, 0.14)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.7)
            }

            // drop highlight for the whole folder
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: Theme.rXl
                color: "transparent"
                border.width: 2
                border.color: Theme.accent
                opacity: folderDrop.containsDrag && !root.dragging ? 1 : 0
                Behavior on opacity { Anim { duration: Theme.durShort } }
            }

            // ── empty, error and loading states ──
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 420)
                spacing: 12
                visible: opacity > 0
                opacity: !folder.loading && (folder.count === 0 || folder.error !== "") ? 1 : 0
                scale: opacity > 0 ? 1 : 0.92
                Behavior on opacity { Anim { duration: Theme.durMed } }
                Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }

                readonly property string kind: folder.error !== "" ? "error" : folder.filter !== "" ? "search" : folder.isTrash ? "trash" : "empty"

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 112
                    implicitHeight: 112
                    // M3 expressive: a soft "cookie" of a shape, not a plain circle
                    radius: parent.kind === "error" ? Theme.rXl : 56
                    rotation: parent.kind === "search" ? 0 : -8
                    color: parent.kind === "error" ? Theme.alpha(Theme.error, 0.14) : Theme.accentContainer
                    FIcon {
                        anchors.centerIn: parent
                        rotation: -parent.rotation
                        icon: ({ error: "folder_off", search: "search_off", trash: "delete", empty: "folder_open" })[parent.parent.kind]
                        size: 52
                        fill: 1
                        color: parent.parent.kind === "error" ? Theme.error : Theme.textOnAccentContainer
                    }
                }
                FText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: ({
                        error: folder.error,
                        search: qsTr("Nothing matches “%1”").arg(folder.filter),
                        trash: qsTr("The Trash is empty"),
                        empty: qsTr("This folder is empty")
                    })[parent.kind]
                    font.pixelSize: Theme.fsXl
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                }
                FText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    dim: true
                    wrapMode: Text.Wrap
                    text: ({
                        error: qsTr("Try another folder."),
                        search: folder.recursive ? qsTr("Searched every subfolder too.") : qsTr("Turn on Subfolders to look deeper."),
                        trash: qsTr("Deleted files show up here until you empty it."),
                        empty: folder.writable ? qsTr("Drop files here, paste with Ctrl+V, or make something new.") : qsTr("You can't add files here.")
                    })[parent.kind]
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    spacing: 8
                    visible: parent.kind === "empty" && folder.writable
                    FButton {
                        text: qsTr("New folder")
                        icon: "create_new_folder"
                        variant: "tonal"
                        onClicked: root.app.promptNewFolder(root)
                    }
                    FButton {
                        visible: Ops.clipboardHasFiles
                        text: qsTr("Paste")
                        icon: "content_paste"
                        onClicked: Ops.paste(folder.path)
                    }
                }
                FButton {
                    Layout.alignment: Qt.AlignHCenter
                    visible: parent.kind === "error"
                    text: qsTr("Go home")
                    icon: "home"
                    variant: "tonal"
                    onClicked: root.navigate(Ops.homePath)
                }
            }

            LoadingIndicator {
                anchors.centerIn: parent
                size: 56
                // only for slow folders: no flash on fast ones
                visible: folder.loading && showTimer.ready
                Timer {
                    id: showTimer
                    property bool ready: false
                    interval: 250
                    running: folder.loading
                    onRunningChanged: if (running) ready = false
                    onTriggered: ready = true
                }
            }
        }

        StatusBar {
            Layout.fillWidth: true
            browser: root
        }
    }
}
