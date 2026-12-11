import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Flamenco.Backend
import Flamenco.Files

// The window's title bar, drawn like the Flamenco Settings header: the app
// badge, "Files › folder", the tabs, and the window buttons. Drag it to move
// the window, double-click to maximize, right-click for the window menu.
Item {
    id: root

    required property var app
    readonly property var win: app
    readonly property bool maximized: win.visibility === Window.Maximized || win.visibility === Window.FullScreen
    readonly property bool focused: win.active

    implicitHeight: 52

    // ── moving the window ──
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

        // ── brand + where you are; as wide as the sidebar so tabs line up with the page ──
        RowLayout {
            Layout.preferredWidth: root.app.prefs.sidebarVisible ? root.app.prefs.sidebarWidth - 12 : implicitWidth + 12
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            spacing: 10
            opacity: root.focused ? 1 : 0.65
            Behavior on opacity { Anim {} }

            FIconButton {
                icon: "side_navigation"
                size: 34
                active: false
                iconColor: Theme.textDim
                tooltip: root.app.prefs.sidebarVisible ? qsTr("Hide sidebar (F9)") : qsTr("Show sidebar (F9)")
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
                    icon: "folder_open"
                    size: 18
                    fill: 1
                    color: Theme.textOnAccent
                }
                HoverHandler { id: badgeHover }
            }

            FText {
                text: qsTr("Files")
                font.pixelSize: Theme.fsLg
                font.weight: Font.Bold
            }
            FIcon {
                visible: root.app.current !== null && !root.app.prefs.sidebarVisible
                icon: "chevron_right"
                size: 16
                color: Theme.textDim
            }
            FText {
                visible: root.app.current !== null && !root.app.prefs.sidebarVisible
                Layout.fillWidth: true
                text: root.app.current?.title ?? ""
                dim: true
                elide: Text.ElideMiddle
            }
            Item {
                visible: root.app.prefs.sidebarVisible
                Layout.fillWidth: true
            }
        }

        TabStrip {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            app: root.app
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
        id: windowMenu
        FMenuItem {
            text: qsTr("New tab")
            glyph: "tab"
            hint: "Ctrl+T"
            onTriggered: root.app.newTab(root.app.current ? root.app.current.path : Ops.homePath, true)
        }
        FMenuItem {
            text: qsTr("New window")
            glyph: "open_in_new"
            hint: "Ctrl+N"
            onTriggered: root.app.newWindow()
        }
        MenuSeparatorLine {}
        FMenuItem {
            text: qsTr("Minimize")
            glyph: "remove"
            onTriggered: root.win.showMinimized()
        }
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
        FMenuItem {
            text: qsTr("Close")
            glyph: "close"
            hint: "Ctrl+Q"
            danger: true
            onTriggered: root.win.close()
        }
    }
}
