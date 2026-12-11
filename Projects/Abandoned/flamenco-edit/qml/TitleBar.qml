import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Flamenco.Backend
import Flamenco.Edit

// The window's title bar, drawn like the Flamenco Settings header and Flamenco
// Files: the app badge, the tabs, the app menu and the window buttons. Drag it
// to move the window, double-click to maximize, right-click for the window menu.
Item {
    id: root

    required property var app
    readonly property var win: app
    readonly property bool maximized: win.visibility === Window.Maximized || win.visibility === Window.FullScreen
    readonly property bool focused: win.active

    implicitHeight: 52

    DragHandler {
        target: null
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveChanged: if (active) root.win.startSystemMove()
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: root.toggleMaximized()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: windowMenu.popup()
    }

    function toggleMaximized() {
        maximized ? win.showNormal() : win.showMaximized();
    }

    // M3 window button: a circle that fills on hover; close turns the error color
    component WindowButton: Rectangle {
        id: wb
        property string icon
        property bool danger: false
        property int iconSize: 18
        signal clicked

        implicitWidth: 34
        implicitHeight: 34
        radius: sl.pressed ? Theme.rSm : height / 2
        color: sl.containsMouse ? (danger ? Theme.error : Theme.surfaceHighest) : "transparent"
        scale: sl.pressed ? 0.88 : 1
        Behavior on color { CAnim { duration: Theme.durShort } }
        Behavior on radius { Anim { duration: Theme.durShort } }
        Behavior on scale { Anim { duration: Theme.durShort; easing.bezierCurve: Theme.curves.springFast } }

        FIcon {
            anchors.centerIn: parent
            icon: wb.icon
            size: wb.iconSize
            weight: 600
            color: sl.containsMouse && wb.danger ? Theme.bg : root.focused ? Theme.text : Theme.textDim
        }
        StateLayer {
            id: sl
            tint: wb.danger ? Theme.bg : Theme.text
            onClicked: wb.clicked()
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 0

        // ── brand; as wide as the sidebar so the tabs line up with the page ──
        RowLayout {
            Layout.preferredWidth: root.app.prefs.sidebarVisible ? root.app.prefs.sidebarWidth - 12 : implicitWidth + 4
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            spacing: 10
            opacity: root.focused ? 1 : 0.65
            Behavior on opacity { Anim {} }

            FIconButton {
                icon: "side_navigation"
                size: 34
                iconColor: Theme.textDim
                tooltip: root.app.prefs.sidebarVisible ? qsTr("Hide folder (F9)") : qsTr("Show folder (F9)")
                onClicked: root.app.prefs.sidebarVisible = !root.app.prefs.sidebarVisible
            }

            Rectangle {
                id: badge
                implicitWidth: 30
                implicitHeight: 30
                radius: Theme.rSm
                color: Theme.accent
                rotation: badgeHover.hovered ? -10 : 0
                Behavior on rotation { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
                Behavior on color { CAnim {} }
                FIcon {
                    anchors.centerIn: parent
                    icon: "edit_note"
                    size: 19
                    fill: 1
                    color: Theme.textOnAccent
                }
                HoverHandler { id: badgeHover }
            }

            FText {
                text: qsTr("Edit")
                font.pixelSize: Theme.fsLg
                font.weight: Font.Bold
            }
            Item {
                visible: root.app.prefs.sidebarVisible
                Layout.fillWidth: true
            }
        }

        TabStrip {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            app: root.app
        }

        FIconButton {
            Layout.leftMargin: 6
            icon: "save"
            size: 34
            visible: root.app.current !== null
            disabled: !(root.app.current?.document.modified ?? false)
            tooltip: qsTr("Save (Ctrl+S)")
            onClicked: root.app.save(root.app.current)
        }
        FIconButton {
            id: menuButton
            icon: "more_vert"
            size: 34
            tooltip: qsTr("Menu")
            onClicked: appMenu.popup(menuButton, 0, menuButton.height + 4)
        }

        // ── window buttons ──
        Row {
            Layout.leftMargin: 8
            spacing: 4
            opacity: root.focused ? 1 : 0.6
            Behavior on opacity { Anim {} }

            WindowButton {
                icon: "remove"
                onClicked: root.win.showMinimized()
            }
            WindowButton {
                icon: root.maximized ? "collapse_content" : "expand_content"
                iconSize: 16
                onClicked: root.toggleMaximized()
            }
            WindowButton {
                icon: "close"
                danger: true
                onClicked: root.win.close()
            }
        }
    }

    FMenu {
        id: appMenu
        readonly property var ed: root.app.current
        FMenuItem { text: qsTr("New document"); glyph: "note_add"; hint: "Ctrl+N"; onTriggered: root.app.newDocument() }
        FMenuItem { text: qsTr("Open…"); glyph: "file_open"; hint: "Ctrl+O"; onTriggered: root.app.openDialog() }
        FMenuItem { text: qsTr("Open folder…"); glyph: "folder_open"; onTriggered: root.app.openFolderDialog() }
        FMenu {
            title: qsTr("Open recent")
            enabled: App.recent.length > 0
            Repeater {
                model: App.recent.slice(0, 10)
                FMenuItem {
                    required property string modelData
                    text: App.fileName(modelData)
                    hint: App.prettyPath(App.parentOf(modelData))
                    glyph: Theme.kindIcon(App.kindOf(modelData))
                    onTriggered: root.app.openFile(modelData, true)
                }
            }
        }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Save"); glyph: "save"; hint: "Ctrl+S"; enabled: appMenu.ed !== null; onTriggered: root.app.save(appMenu.ed) }
        FMenuItem { text: qsTr("Save as…"); glyph: "save_as"; hint: "Ctrl+Shift+S"; enabled: appMenu.ed !== null; onTriggered: root.app.saveAs(appMenu.ed) }
        FMenuItem { text: qsTr("Save all"); glyph: "library_add_check"; hint: "Ctrl+Alt+S"; enabled: root.app.tabs.some(t => t.document.modified); onTriggered: root.app.saveAll() }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Find and replace"); glyph: "find_replace"; hint: "Ctrl+H"; enabled: appMenu.ed !== null; onTriggered: appMenu.ed.openFind(true) }
        FMenuItem { text: qsTr("Go to line"); glyph: "move_down"; hint: "Ctrl+L"; enabled: appMenu.ed !== null; onTriggered: root.app.goToLine() }
        FMenuItem { text: qsTr("Show in Files"); glyph: "folder_open"; enabled: appMenu.ed !== null && !appMenu.ed.document.untitled; onTriggered: App.showInFiles(appMenu.ed.document.path) }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Wrap lines"); checkable: true; checked: root.app.prefs.wrap; hint: "Alt+Z"; onTriggered: root.app.prefs.wrap = !root.app.prefs.wrap }
        FMenuItem { text: qsTr("Preferences"); glyph: "tune"; hint: "Ctrl+,"; onTriggered: root.app.showPreferences() }
        FMenuItem { text: qsTr("Keyboard shortcuts"); glyph: "keyboard"; hint: "F1"; onTriggered: root.app.showShortcuts() }
        FMenuItem { text: qsTr("New window"); glyph: "open_in_new"; hint: "Ctrl+Shift+N"; onTriggered: App.newWindow() }
    }

    FMenu {
        id: windowMenu
        FMenuItem { text: qsTr("Minimize"); glyph: "remove"; onTriggered: root.win.showMinimized() }
        FMenuItem {
            text: root.maximized ? qsTr("Restore") : qsTr("Maximize")
            glyph: root.maximized ? "collapse_content" : "expand_content"
            onTriggered: root.toggleMaximized()
        }
        FMenuItem {
            text: root.win.visibility === Window.FullScreen ? qsTr("Leave full screen") : qsTr("Full screen")
            glyph: "fullscreen"
            hint: "F11"
            onTriggered: root.win.visibility === Window.FullScreen ? root.win.showNormal() : root.win.showFullScreen()
        }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Close"); glyph: "close"; hint: "Ctrl+Q"; danger: true; onTriggered: root.win.close() }
    }
}
