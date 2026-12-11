import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Backend
import Flamenco.Edit

// One tab: the text, its line numbers, a find bar, and a banner when the file
// changes on disk or can't be written.
Item {
    id: root

    required property var app
    readonly property var prefs: app.prefs
    property int untitledNumber: 0
    readonly property alias document: doc
    readonly property alias edit: edit

    readonly property string title: doc.untitled ? qsTr("Untitled %1").arg(untitledNumber || 1) : doc.title
    readonly property string kind: doc.untitled ? "text" : App.kindOf(doc.path)
    readonly property int tabWidth: prefs.tabWidth
    readonly property string indentUnit: prefs.insertSpaces ? " ".repeat(tabWidth) : "\t"
    // re-read on every move and edit
    readonly property int line: { edit.length; return doc.lineOf(edit.cursorPosition); }
    readonly property int column: { edit.length; return doc.columnOf(edit.cursorPosition, tabWidth); }
    readonly property int selectedChars: edit.selectionEnd - edit.selectionStart

    function load(path) {
        const err = doc.load(path);
        if (!err) {
            edit.cursorPosition = 0;
            flick.contentY = 0;
        }
        return err;
    }
    function focusEditor() {
        edit.forceActiveFocus();
    }
    function goTo(lineNo, col) {
        const p = doc.positionOf(lineNo, col ?? 1);
        edit.select(p, p);
        // centre it, so it's easy to find
        const r = edit.positionToRectangle(p);
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, r.y - flick.height / 3));
        focusEditor();
    }
    function apply(sel) {
        if (sel && sel.start !== undefined)
            edit.select(sel.start, sel.end);
    }

    // ── line edits (Document does them as one undo step each) ──
    function toggleComment() {
        if (!doc.commentMarker && !doc.language)
            return app.toast(qsTr("Plain text has no comments"), "", false);
        apply(doc.toggleComment(edit.selectionStart, edit.selectionEnd));
    }
    function duplicateLines() { apply(doc.duplicateLines(edit.selectionStart, edit.selectionEnd)); }
    function deleteLines() { apply(doc.deleteLines(edit.selectionStart, edit.selectionEnd)); }
    function moveLines(dir) { apply(doc.moveLines(edit.selectionStart, edit.selectionEnd, dir)); }
    function changeCase(mode) { apply(doc.changeCase(edit.selectionStart, edit.selectionEnd, mode)); }
    function sortLines() { apply(doc.sortLines(edit.selectionStart, edit.selectionEnd)); }

    // ── find ──
    function openFind(replace) {
        const sel = edit.selectedText;
        if (sel && sel.indexOf(" ") < 0 && sel.length < 200)
            findBar.query = sel;
        findBar.open(replace);
    }
    function findNext(backward) {
        if (!findBar.query)
            return openFind(false);
        findBar.step(backward);
    }

    Document {
        id: doc
        textDocument: edit.textDocument
        colors: Theme.syntax
        onReloaded: root.app.toast(qsTr("“%1” was changed by another program and reloaded").arg(root.title), "", false)
    }

    FontMetrics {
        id: fm
        font: edit.font
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── changed on disk / read-only ──
        Rectangle {
            id: banner
            readonly property string mode: doc.deletedOnDisk ? "deleted" : doc.changedOnDisk ? "changed" : doc.readOnly ? "readonly" : ""
            Layout.fillWidth: true
            Layout.margins: visible ? 10 : 0
            Layout.bottomMargin: 0
            visible: mode !== ""
            implicitHeight: bannerRow.implicitHeight + 16
            radius: Theme.rLg
            color: mode === "readonly" ? Theme.surfaceHigh : Theme.alpha(Theme.warning, 0.16)

            RowLayout {
                id: bannerRow
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 8
                spacing: 12
                FIcon {
                    icon: banner.mode === "readonly" ? "lock" : banner.mode === "deleted" ? "delete" : "sync_problem"
                    color: banner.mode === "readonly" ? Theme.textDim : Theme.warning
                    fill: 1
                }
                FText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: banner.mode === "deleted" ? qsTr("The file was deleted or moved. Save to write it again.")
                        : banner.mode === "changed" ? qsTr("The file changed on disk while you were editing it.")
                        : qsTr("You can't save changes to this file.")
                }
                FButton {
                    visible: banner.mode === "changed"
                    text: qsTr("Reload")
                    variant: "tonal"
                    implicitHeight: 34
                    onClicked: {
                        const pos = edit.cursorPosition;
                        const err = doc.reload();
                        if (err)
                            root.app.toast(err, "", true);
                        else
                            edit.cursorPosition = Math.min(pos, edit.length);
                    }
                }
                FButton {
                    visible: banner.mode === "changed" || banner.mode === "deleted"
                    text: qsTr("Keep mine")
                    variant: "text"
                    implicitHeight: 34
                    onClicked: doc.keepMine()
                }
                FButton {
                    visible: banner.mode === "readonly"
                    text: qsTr("Save as…")
                    variant: "text"
                    implicitHeight: 34
                    onClicked: root.app.saveAs(root)
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ── line numbers ──
            LineGutter {
                id: gutter
                visible: root.prefs.lineNumbers
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: visible ? neededWidth + 6 : 0
                document: edit.textDocument
                textY: edit.topPadding - flick.contentY
                currentLine: root.line
                font.family: Theme.monoFamily
                font.pixelSize: edit.font.pixelSize
                font.features: { "tnum": 1 }
                color: Theme.alpha(Theme.textDim, 0.6)
                currentColor: Theme.accent
                padding: 10

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    // click a number: select the line; drag: select lines
                    property int anchorLine: 1
                    function lineRange(a, b) {
                        const from = doc.positionOf(Math.min(a, b), 1);
                        const last = Math.max(a, b);
                        const to = last >= doc.lineCount ? edit.length : doc.positionOf(last + 1, 1);
                        edit.select(from, to);
                    }
                    onPressed: mouse => {
                        anchorLine = gutter.lineAt(mouse.y);
                        lineRange(anchorLine, anchorLine);
                        edit.forceActiveFocus();
                    }
                    onPositionChanged: mouse => {
                        if (pressed)
                            lineRange(anchorLine, gutter.lineAt(mouse.y));
                    }
                }
            }

            Flickable {
                id: flick
                anchors.left: gutter.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                clip: true
                // dragging selects text; the wheel scrolls (SmoothWheel)
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: edit.width
                contentHeight: edit.height

                function ensureVisible(r) {
                    const m = fm.height;
                    if (r.y < contentY + m)
                        contentY = Math.max(0, r.y - m);
                    else if (r.y + r.height > contentY + height - m)
                        contentY = Math.min(Math.max(0, contentHeight - height), r.y + r.height - height + m);
                    if (!root.prefs.wrap) {
                        const mx = fm.averageCharacterWidth * 4;
                        if (r.x < contentX + mx)
                            contentX = Math.max(0, r.x - mx);
                        else if (r.x > contentX + width - mx)
                            contentX = Math.min(Math.max(0, contentWidth - width), r.x - width + mx);
                    }
                }

                // current line, behind the text: the whole block, wrapped lines too
                Rectangle {
                    readonly property rect block: { edit.cursorRectangle; edit.length; edit.width; return doc.blockRect(edit.cursorPosition); }
                    visible: root.prefs.highlightLine && edit.selectionStart === edit.selectionEnd
                    x: 0
                    width: Math.max(flick.width, edit.width)
                    y: block.y + edit.topPadding
                    height: Math.max(block.height, fm.height)
                    color: Theme.currentLine
                }

                // matching brackets
                Repeater {
                    model: {
                        edit.length;
                        if (!edit.activeFocus || edit.selectionStart !== edit.selectionEnd)
                            return [];
                        const p = edit.cursorPosition;
                        const m = doc.matchingBracket(p);
                        if (m < 0)
                            return [];
                        const here = "([{)]}".indexOf(edit.getText(p, p + 1)) >= 0 ? p : p - 1;
                        return [here, m];
                    }
                    Rectangle {
                        required property int modelData
                        readonly property rect r: edit.positionToRectangle(modelData)
                        x: r.x - 1
                        y: r.y
                        width: Math.max(fm.averageCharacterWidth, edit.positionToRectangle(modelData + 1).x - r.x) + 2
                        height: r.height
                        radius: Theme.rXs / 2
                        color: Theme.alpha(Theme.accent, 0.18)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.55)
                    }
                }

                TextEdit {
                    id: edit
                    width: root.prefs.wrap ? flick.width : Math.max(flick.width, implicitWidth)
                    height: Math.max(flick.height, implicitHeight)
                    textFormat: TextEdit.PlainText
                    wrapMode: root.prefs.wrap ? TextEdit.Wrap : TextEdit.NoWrap
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(root.prefs.fontSize * Theme.scale)
                    color: Theme.text
                    selectionColor: Theme.selection
                    selectedTextColor: Theme.text
                    selectByMouse: true
                    persistentSelection: true
                    mouseSelectionMode: TextEdit.SelectCharacters
                    tabStopDistance: fm.advanceWidth(" ") * root.tabWidth
                    leftPadding: root.prefs.lineNumbers ? 6 : 20
                    rightPadding: 24
                    topPadding: 12
                    // scroll past the end, so the last line can come up to eye level
                    bottomPadding: Math.max(12, flick.height * 0.4)
                    readOnly: false

                    onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)

                    cursorDelegate: Rectangle {
                        width: 2
                        radius: 1
                        color: Theme.accent
                    }

                    // smart keys: indentation, brackets, Home
                    Keys.onPressed: event => root.handleKey(event)
                }

                SmoothWheel {
                    id: wheel
                    view: flick
                    enabled: !(Qt.application.keyboardModifiers & Qt.ControlModifier)
                }
                // sideways: touchpads, tilt wheels and Shift+wheel, when lines don't wrap
                WheelHandler {
                    target: null
                    orientation: Qt.Horizontal
                    enabled: !root.prefs.wrap
                    onWheel: event => {
                        const d = event.pixelDelta.x !== 0 ? -event.pixelDelta.x : -event.angleDelta.x / 120 * 80;
                        flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX + d));
                    }
                }
                // Ctrl+wheel zooms
                WheelHandler {
                    target: null
                    acceptedModifiers: Qt.ControlModifier
                    onWheel: event => root.app.zoom(event.angleDelta.y > 0 ? 1 : -1)
                }

                ScrollBar.vertical: FScrollBar {
                    onPressedChanged: if (pressed) wheel.halt()
                }
                ScrollBar.horizontal: FScrollBar {}
            }

            // right-click menu
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: (point, button) => {
                    edit.forceActiveFocus();
                    // outside the selection: put the cursor there first
                    const local = edit.mapFromItem(flick.parent, point.position.x, point.position.y);
                    const p = edit.positionAt(local.x, local.y);
                    if (p < edit.selectionStart || p > edit.selectionEnd)
                        edit.cursorPosition = p;
                    editMenu.popup();
                }
            }

            FindBar {
                id: findBar
                editor: root
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 10
                anchors.rightMargin: 18
                width: Math.min(parent.width - 36, 440)
            }
        }
    }

    function handleKey(event) {
        const mods = event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
        const s = edit.selectionStart, e = edit.selectionEnd;
        const multiLine = doc.lineOf(s) !== doc.lineOf(e);

        if (event.key === Qt.Key_Tab && mods === 0) {
            if (multiLine) {
                apply(doc.indent(s, e, indentUnit));
            } else {
                // spaces up to the next tab stop, like a real tab would
                const col = doc.columnOf(s, tabWidth) - 1;
                const unit = prefs.insertSpaces ? " ".repeat(tabWidth - col % tabWidth) : "\t";
                edit.remove(s, e);
                edit.insert(s, unit);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && mods === Qt.ShiftModifier)) {
            apply(doc.dedent(s, e, tabWidth));
            event.accepted = true;
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (mods === 0 || mods === Qt.ShiftModifier) && prefs.autoIndent) {
            // keep the indentation; one more after an opening bracket
            let ws = doc.leadingSpace(s);
            const lineStart = doc.positionOf(doc.lineOf(s), 1);
            if (s - lineStart < ws.length)
                ws = ws.slice(0, s - lineStart);
            const before = edit.getText(Math.max(0, s - 1), s);
            const after = edit.getText(e, e + 1);
            const opens = "([{".indexOf(before) >= 0;
            edit.remove(s, e);
            if (opens && after === ")]}"["([{".indexOf(before)]) {
                // {|} → {\n    |\n}
                edit.insert(s, "\n" + ws + indentUnit + "\n" + ws);
                edit.cursorPosition = s + 1 + ws.length + indentUnit.length;
            } else {
                edit.insert(s, "\n" + ws + (opens ? indentUnit : ""));
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Home && (mods === 0 || mods === Qt.ShiftModifier) && !prefs.wrap) {
            // first press: to the text; again: to the very start
            const lineStart = doc.positionOf(doc.lineOf(edit.cursorPosition), 1);
            const textStart = lineStart + doc.leadingSpace(edit.cursorPosition).length;
            const target = edit.cursorPosition === textStart ? lineStart : textStart;
            if (mods === Qt.ShiftModifier)
                edit.moveCursorSelection(target, TextEdit.SelectCharacters);
            else
                edit.cursorPosition = target;
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace && mods === 0 && s === e && prefs.autoClose) {
            // inside an empty pair: delete both
            const pair = edit.getText(Math.max(0, s - 1), s + 1);
            if (["()", "[]", "{}", "\"\"", "''", "``"].includes(pair)) {
                edit.remove(s - 1, s + 1);
                event.accepted = true;
            }
        } else if (prefs.autoClose && event.text.length === 1 && (mods === 0 || mods === Qt.ShiftModifier)) {
            const ch = event.text;
            const pairs = { "(": ")", "[": "]", "{": "}", "\"": "\"", "'": "'", "`": "`" };
            const next = edit.getText(e, e + 1);
            if (s === e && ")]}\"'`".indexOf(ch) >= 0 && next === ch) {
                // typing the closer that's already there: step over it
                edit.cursorPosition = e + 1;
                event.accepted = true;
            } else if (pairs[ch] !== undefined) {
                const quote = "\"'`".indexOf(ch) >= 0;
                const prev = edit.getText(Math.max(0, s - 1), s);
                if (s !== e) {
                    // wrap the selection
                    const text = edit.getText(s, e);
                    edit.remove(s, e);
                    edit.insert(s, ch + text + pairs[ch]);
                    edit.select(s + 1, s + 1 + text.length);
                    event.accepted = true;
                } else if ((!next || /[\s)\]};,]/.test(next)) && !(quote && /[\w]/.test(prev))) {
                    edit.insert(s, ch + pairs[ch]);
                    edit.cursorPosition = s + 1;
                    event.accepted = true;
                }
            }
        }
    }

    FMenu {
        id: editMenu
        FMenuItem { text: qsTr("Undo"); glyph: "undo"; hint: "Ctrl+Z"; enabled: edit.canUndo; onTriggered: edit.undo() }
        FMenuItem { text: qsTr("Redo"); glyph: "redo"; hint: "Ctrl+Shift+Z"; enabled: edit.canRedo; onTriggered: edit.redo() }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Cut"); glyph: "content_cut"; hint: "Ctrl+X"; enabled: root.selectedChars > 0; onTriggered: edit.cut() }
        FMenuItem { text: qsTr("Copy"); glyph: "content_copy"; hint: "Ctrl+C"; enabled: root.selectedChars > 0; onTriggered: edit.copy() }
        FMenuItem { text: qsTr("Paste"); glyph: "content_paste"; hint: "Ctrl+V"; enabled: edit.canPaste; onTriggered: edit.paste() }
        FMenuItem { text: qsTr("Select all"); glyph: "select_all"; hint: "Ctrl+A"; onTriggered: edit.selectAll() }
        MenuSeparatorLine {}
        FMenuItem { text: qsTr("Toggle comment"); glyph: "code"; hint: "Ctrl+/"; onTriggered: root.toggleComment() }
        FMenuItem { text: qsTr("Duplicate line"); glyph: "content_copy"; hint: "Ctrl+D"; onTriggered: root.duplicateLines() }
        FMenuItem { text: qsTr("Delete line"); glyph: "backspace"; hint: "Ctrl+Shift+K"; onTriggered: root.deleteLines() }
        FMenu {
            title: qsTr("Transform")
            FMenuItem { text: qsTr("UPPERCASE"); glyph: "text_fields"; hint: "Ctrl+U"; enabled: root.selectedChars > 0; onTriggered: root.changeCase("upper") }
            FMenuItem { text: qsTr("lowercase"); glyph: "text_fields"; hint: "Ctrl+Shift+U"; enabled: root.selectedChars > 0; onTriggered: root.changeCase("lower") }
            FMenuItem { text: qsTr("Title Case"); glyph: "text_fields"; enabled: root.selectedChars > 0; onTriggered: root.changeCase("title") }
            FMenuItem { text: qsTr("Sort lines"); glyph: "sort"; onTriggered: root.sortLines() }
            FMenuItem { text: qsTr("Trim trailing spaces"); glyph: "format_clear"; onTriggered: doc.trimTrailingSpace() }
        }
    }
}
