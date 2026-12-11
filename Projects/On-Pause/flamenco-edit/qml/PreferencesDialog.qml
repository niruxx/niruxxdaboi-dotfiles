import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// The editor's own settings. Colors, fonts, shapes and motion come from
// Flamenco Shell, so the last section hands off to its Appearance page.
FDialog {
    id: root

    required property var app
    readonly property var prefs: app.prefs

    title: qsTr("Preferences")
    icon: "tune"
    width: Math.min(parent ? parent.width - 48 : 520, 520)

    component Section: FText {
        Layout.fillWidth: true
        Layout.topMargin: 6
        font.pixelSize: Theme.fsSm
        font.weight: Font.Bold
        color: Theme.accent
    }
    component SwitchRow: RowLayout {
        id: sr
        property string icon
        property string label
        property string sub: ""
        property bool checked
        signal toggled
        Layout.fillWidth: true
        spacing: 14
        FIcon {
            icon: sr.icon
            color: Theme.textDim
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            FText {
                Layout.fillWidth: true
                text: sr.label
                elide: Text.ElideRight
            }
            FText {
                visible: sr.sub !== ""
                Layout.fillWidth: true
                text: sr.sub
                dim: true
                font.pixelSize: Theme.fsXs
                wrapMode: Text.Wrap
            }
        }
        FSwitch {
            checked: sr.checked
            onToggled: sr.toggled()
        }
    }

    Flickable {
        id: body
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, (root.parent ? root.parent.height : 700) - 260)
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: FScrollBar {}

        ColumnLayout {
            id: content
            // room for the scrollbar
            width: body.width - 14
            spacing: 12

            Section { text: qsTr("Text") }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                FIcon {
                    icon: "format_size"
                    color: Theme.textDim
                }
                FText {
                    Layout.fillWidth: true
                    text: qsTr("Font size")
                }
                FIconButton {
                    icon: "remove"
                    size: 32
                    flat: false
                    onClicked: root.app.zoom(-1)
                }
                FText {
                    Layout.preferredWidth: 36
                    horizontalAlignment: Text.AlignHCenter
                    text: root.prefs.fontSize
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                FIconButton {
                    icon: "add"
                    size: 32
                    flat: false
                    onClicked: root.app.zoom(1)
                }
            }
            // a sample in the editor's font and the shell's syntax colors
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: sample.implicitHeight + 20
                radius: Theme.rMd
                color: Theme.surface
                Text {
                    id: sample
                    anchors.fill: parent
                    anchors.margins: 10
                    textFormat: Text.StyledText
                    font.family: Theme.monoFamily
                    font.pixelSize: root.prefs.fontSize
                    color: Theme.text
                    elide: Text.ElideRight
                    readonly property var s: Theme.syntax
                    text: "<font color='" + s.keyword + "'>fn</font> <font color='" + s.function + "'>greet</font>(name: <font color='" + s.type + "'>&amp;str</font>) {<br>"
                        + "&nbsp;&nbsp;<font color='" + s.comment + "'><i>// " + qsTr("follows your shell") + "</i></font><br>"
                        + "&nbsp;&nbsp;println!(<font color='" + s.string + "'>\"hi {}\"</font>, name, <font color='" + s.number + "'>42</font>);<br>}"
                }
            }

            SwitchRow { icon: "wrap_text"; label: qsTr("Wrap long lines"); checked: root.prefs.wrap; onToggled: root.prefs.wrap = !root.prefs.wrap }
            SwitchRow { icon: "format_list_numbered"; label: qsTr("Line numbers"); checked: root.prefs.lineNumbers; onToggled: root.prefs.lineNumbers = !root.prefs.lineNumbers }
            SwitchRow { icon: "highlight"; label: qsTr("Highlight the current line"); checked: root.prefs.highlightLine; onToggled: root.prefs.highlightLine = !root.prefs.highlightLine }

            Section { text: qsTr("Typing") }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                FIcon {
                    icon: "keyboard_tab"
                    color: Theme.textDim
                }
                FText {
                    Layout.fillWidth: true
                    text: qsTr("Tab width")
                }
                FSegmented {
                    segmentWidth: 52
                    implicitHeight: 36
                    options: [{ value: 2, label: "2" }, { value: 4, label: "4" }, { value: 8, label: "8" }]
                    current: root.prefs.tabWidth
                    onSelected: v => root.prefs.tabWidth = v
                }
            }
            SwitchRow { icon: "space_bar"; label: qsTr("Indent with spaces"); sub: qsTr("Tab inserts spaces instead of a tab character"); checked: root.prefs.insertSpaces; onToggled: root.prefs.insertSpaces = !root.prefs.insertSpaces }
            SwitchRow { icon: "format_indent_increase"; label: qsTr("Keep indentation on new lines"); checked: root.prefs.autoIndent; onToggled: root.prefs.autoIndent = !root.prefs.autoIndent }
            SwitchRow { icon: "data_object"; label: qsTr("Close brackets and quotes"); checked: root.prefs.autoClose; onToggled: root.prefs.autoClose = !root.prefs.autoClose }
            SwitchRow { icon: "format_clear"; label: qsTr("Trim trailing spaces on save"); checked: root.prefs.trimOnSave; onToggled: root.prefs.trimOnSave = !root.prefs.trimOnSave }

            Section { text: qsTr("Appearance") }

            FText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                dim: true
                font.pixelSize: Theme.fsSm
                text: Shell.followsSystem
                    ? qsTr("Flamenco Shell isn't set up, so Edit uses the Flamenco palette and follows the desktop's light or dark mode.")
                    : qsTr("Colors, syntax highlighting, fonts, corner roundness and motion follow Flamenco Shell, and change with it.")
            }
            RowLayout {
                Layout.fillWidth: true
                visible: !Shell.followsSystem
                spacing: 10
                FSegmented {
                    implicitHeight: 36
                    segmentWidth: 96
                    options: [{ value: "light", label: qsTr("Light"), icon: "light_mode" }, { value: "dark", label: qsTr("Dark"), icon: "dark_mode" }]
                    current: Shell.dark ? "dark" : "light"
                    onSelected: v => Shell.setShellMode(v)
                }
                Item { Layout.fillWidth: true }
                FButton {
                    text: qsTr("Appearance")
                    icon: "palette"
                    variant: "tonal"
                    implicitHeight: 36
                    onClicked: Shell.openShellSettings("appearance")
                }
            }
        }
    }

    actions: [
        FButton {
            text: qsTr("Done")
            onClicked: root.close()
        }
    ]
}
