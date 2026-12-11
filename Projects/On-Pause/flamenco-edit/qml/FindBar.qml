import QtQuick
import QtQuick.Layouts
import Flamenco.Edit

// Find and replace: a floating card at the top right of the document that
// springs in, like the shell's popups.
Item {
    id: root

    required property var editor
    readonly property var doc: editor.document
    readonly property var edit: editor.edit
    property alias query: findField.text
    property bool shown: false
    property bool replacing: false
    property bool caseSensitive: false
    property bool wholeWord: false
    property bool regex: false
    property int count: 0
    property bool notFound: false
    readonly property var flags: ({ caseSensitive: caseSensitive, wholeWord: wholeWord, regex: regex })
    readonly property string regexError: regex && query ? doc.regexError(query) : ""

    implicitHeight: card.implicitHeight
    visible: card.opacity > 0
    z: 10

    function open(replace) {
        replacing = replace;
        shown = true;
        findField.focusInput();
        findField.input.selectAll();
        recount();
    }
    function close() {
        shown = false;
        editor.focusEditor();
    }
    function recount() {
        count = query && !regexError ? doc.countMatches(query, flags) : 0;
    }
    // the next match after the selection (or before it, going back)
    function step(backward) {
        if (!query || regexError)
            return;
        const m = doc.find(query, backward ? edit.selectionStart : edit.selectionEnd, backward, flags);
        notFound = m.start === undefined;
        if (notFound)
            return;
        edit.select(m.start, m.end);
    }
    function replaceOne() {
        const m = doc.replaceOne(query, replaceField.text, edit.selectionStart, edit.selectionEnd, flags);
        if (m.start !== undefined)
            edit.select(m.start, m.end);
        recount();
    }
    function replaceAll() {
        const n = doc.replaceAll(query, replaceField.text, flags);
        editor.app.toast(n === 0 ? qsTr("Nothing to replace") : n === 1 ? qsTr("Replaced 1 match") : qsTr("Replaced %1 matches").arg(n), "", false);
        recount();
    }

    onFlagsChanged: if (shown) { recount(); }
    Connections {
        target: root.edit
        enabled: root.shown
        // edits change the count; wait for a pause in typing
        function onLengthChanged() { recountLater.restart(); }
    }
    Timer {
        id: recountLater
        interval: 300
        onTriggered: root.recount()
    }

    Shadow {
        anchors.fill: card
        radius: card.radius
        scale: card.scale
        opacity: card.opacity
        offsetY: 4
    }

    Rectangle {
        id: card
        width: parent.width
        implicitHeight: col.implicitHeight + 16
        radius: Theme.rLg
        color: Theme.surfaceHigh
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.6)
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.92
        transformOrigin: Item.TopRight
        Behavior on opacity { Anim { duration: Theme.durShort } }
        Behavior on scale { Anim { duration: Theme.durLong; easing.bezierCurve: Theme.curves.spring } }
        Behavior on implicitHeight { Anim { duration: Theme.durMed; easing.bezierCurve: Theme.curves.emphasizedDecel } }
        clip: true

        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                FIconButton {
                    icon: root.replacing ? "expand_less" : "expand_more"
                    size: 32
                    iconColor: Theme.textDim
                    tooltip: root.replacing ? qsTr("Hide replace") : qsTr("Replace (Ctrl+H)")
                    onClicked: root.replacing = !root.replacing
                }

                FTextField {
                    id: findField
                    Layout.fillWidth: true
                    implicitHeight: 38
                    icon: "search"
                    placeholder: qsTr("Find")
                    border.color: root.regexError || (root.notFound && root.query) ? Theme.error : input.activeFocus ? Theme.accent : Theme.border
                    onEdited: {
                        root.notFound = false;
                        root.recount();
                        // jump to the first match from where the cursor is, as you type
                        if (root.query && !root.regexError) {
                            const m = root.doc.find(root.query, root.edit.selectionStart, false, root.flags);
                            root.notFound = m.start === undefined;
                            if (!root.notFound)
                                root.edit.select(m.start, m.end);
                        }
                    }
                    onKeyPressed: event => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.step(event.modifiers & Qt.ShiftModifier);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            root.close();
                            event.accepted = true;
                        }
                    }

                    FText {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.query !== ""
                        text: root.regexError ? qsTr("Bad pattern") : root.count === 0 ? qsTr("No results") : root.count === 1 ? qsTr("1 match") : qsTr("%1 matches").arg(root.count)
                        color: root.regexError || root.count === 0 ? Theme.error : Theme.textDim
                        font.pixelSize: Theme.fsXs
                        font.features: { "tnum": 1 }
                    }
                }

                FIconButton {
                    icon: "keyboard_arrow_up"
                    size: 32
                    tooltip: qsTr("Previous (Shift+Enter)")
                    disabled: root.count === 0
                    onClicked: root.step(true)
                }
                FIconButton {
                    icon: "keyboard_arrow_down"
                    size: 32
                    tooltip: qsTr("Next (Enter)")
                    disabled: root.count === 0
                    onClicked: root.step(false)
                }
                FIconButton {
                    icon: "close"
                    size: 32
                    iconColor: Theme.textDim
                    tooltip: qsTr("Close (Esc)")
                    onClicked: root.close()
                }
            }

            // options
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 36
                spacing: 6

                component Toggle: Rectangle {
                    id: tg
                    property string icon
                    property string label
                    property bool on: false
                    signal toggled
                    implicitHeight: 28
                    implicitWidth: tgRow.implicitWidth + 20
                    radius: on ? Theme.rSm : height / 2
                    color: on ? Theme.accentContainer : "transparent"
                    border.width: on ? 0 : 1
                    border.color: Theme.alpha(Theme.border, 0.8)
                    Behavior on radius { Anim { easing.bezierCurve: Theme.curves.spring } }
                    Behavior on color { CAnim { duration: Theme.durShort } }
                    Row {
                        id: tgRow
                        anchors.centerIn: parent
                        spacing: 4
                        FIcon {
                            icon: tg.on ? "check" : tg.icon
                            size: 16
                            color: tg.on ? Theme.textOnContainer : Theme.textDim
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        FText {
                            text: tg.label
                            font.pixelSize: Theme.fsXs
                            font.weight: Font.DemiBold
                            color: tg.on ? Theme.textOnContainer : Theme.textDim
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    StateLayer {
                        tint: Theme.text
                        onClicked: tg.toggled()
                    }
                }

                Toggle { icon: "match_case"; label: qsTr("Case"); on: root.caseSensitive; onToggled: root.caseSensitive = !root.caseSensitive }
                Toggle { icon: "match_word"; label: qsTr("Word"); on: root.wholeWord; onToggled: root.wholeWord = !root.wholeWord }
                Toggle { icon: "regular_expression"; label: qsTr("Regex"); on: root.regex; onToggled: root.regex = !root.regex }
                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 36
                visible: root.replacing
                spacing: 6

                FTextField {
                    id: replaceField
                    Layout.fillWidth: true
                    implicitHeight: 38
                    icon: "find_replace"
                    placeholder: root.regex ? qsTr("Replace (\\1 for groups)") : qsTr("Replace")
                    onKeyPressed: event => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            (event.modifiers & Qt.ControlModifier) ? root.replaceAll() : root.replaceOne();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            root.close();
                            event.accepted = true;
                        }
                    }
                }
                FButton {
                    text: qsTr("Replace")
                    variant: "tonal"
                    implicitHeight: 36
                    disabled: root.count === 0
                    onClicked: root.replaceOne()
                }
                FButton {
                    text: qsTr("All")
                    implicitHeight: 36
                    disabled: root.count === 0
                    onClicked: root.replaceAll()
                }
            }
        }
    }
}
