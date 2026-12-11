import QtQuick
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// Where the cursor is on the left; language, indentation, line endings and
// encoding as chips on the right (each opens its picker).
Item {
    id: root

    required property var app
    required property var editor
    readonly property var doc: editor?.document ?? null
    readonly property var prefs: app.prefs

    implicitHeight: 40

    component Chip: Rectangle {
        id: chip
        property string icon
        property string text
        property bool interactive: true
        signal clicked

        implicitHeight: 28
        implicitWidth: chipRow.implicitWidth + 20
        radius: sl.pressed ? Theme.rSm : height / 2
        color: sl.containsMouse ? Theme.surfaceHighest : "transparent"
        Behavior on radius { Anim { duration: Theme.durShort } }
        Behavior on color { CAnim { duration: Theme.durShort } }

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 5
            FIcon {
                visible: chip.icon !== ""
                icon: chip.icon
                size: 16
                color: Theme.textDim
                anchors.verticalCenter: parent.verticalCenter
            }
            FText {
                text: chip.text
                dim: true
                font.pixelSize: Theme.fsSm
                font.features: { "tnum": 1 }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        StateLayer {
            id: sl
            visible: chip.interactive
            tint: Theme.text
            onClicked: chip.clicked()
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 2

        Chip {
            icon: "location_on"
            text: {
                if (!root.editor)
                    return "";
                const pos = qsTr("Ln %1, Col %2").arg(root.editor.line).arg(root.editor.column);
                const n = root.editor.selectedChars;
                return n > 0 ? pos + " · " + qsTr("%1 selected").arg(n) : pos;
            }
            onClicked: root.app.goToLine()
        }
        Chip {
            visible: root.doc?.modified ?? false
            interactive: false
            icon: "edit"
            text: qsTr("Unsaved")
        }

        Item { Layout.fillWidth: true }

        Chip {
            visible: root.doc?.large ?? false
            interactive: false
            icon: "speed"
            text: qsTr("Large file: no highlighting")
        }
        Chip {
            icon: root.prefs.wrap ? "wrap_text" : "notes"
            text: root.prefs.wrap ? qsTr("Wrap") : qsTr("No wrap")
            onClicked: root.prefs.wrap = !root.prefs.wrap
        }
        Chip {
            id: indentChip
            icon: "format_indent_increase"
            text: root.prefs.insertSpaces ? qsTr("Spaces: %1").arg(root.prefs.tabWidth) : qsTr("Tabs: %1").arg(root.prefs.tabWidth)
            onClicked: indentMenu.popup(indentChip, 0, -indentMenu.implicitHeight - 4)
        }
        Chip {
            id: eolChip
            text: root.doc?.lineEnding ?? "LF"
            onClicked: eolMenu.popup(eolChip, 0, -eolMenu.implicitHeight - 4)
        }
        Chip {
            text: root.doc?.encoding ?? "UTF-8"
            interactive: false
        }
        Chip {
            icon: "code"
            text: root.doc?.languageLabel ?? ""
            onClicked: root.app.showLanguagePicker()
        }
    }

    FMenu {
        id: indentMenu
        FMenuItem { text: qsTr("Indent with spaces"); checkable: true; checked: root.prefs.insertSpaces; onTriggered: root.prefs.insertSpaces = true }
        FMenuItem { text: qsTr("Indent with tabs"); checkable: true; checked: !root.prefs.insertSpaces; onTriggered: root.prefs.insertSpaces = false }
        MenuSeparatorLine {}
        Repeater {
            model: [2, 3, 4, 8]
            FMenuItem {
                required property int modelData
                text: qsTr("Width: %1").arg(modelData)
                checkable: true
                checked: root.prefs.tabWidth === modelData
                onTriggered: root.prefs.tabWidth = modelData
            }
        }
    }
    FMenu {
        id: eolMenu
        FMenuItem { text: qsTr("LF (Linux, macOS)"); checkable: true; checked: root.doc?.lineEnding === "LF"; onTriggered: root.doc.lineEnding = "LF" }
        FMenuItem { text: qsTr("CRLF (Windows)"); checkable: true; checked: root.doc?.lineEnding === "CRLF"; onTriggered: root.doc.lineEnding = "CRLF" }
    }
}
