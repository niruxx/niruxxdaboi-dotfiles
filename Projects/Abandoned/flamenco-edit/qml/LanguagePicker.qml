import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Edit

// Pick the syntax highlighting: a search field over KSyntaxHighlighting's 300+
// languages, the current one ticked.
FDialog {
    id: root

    property var document: null
    property var all: []
    readonly property var shown: {
        const q = search.text.trim().toLowerCase();
        return q ? all.filter(l => l.label.toLowerCase().includes(q) || l.section.toLowerCase().includes(q)) : all;
    }

    function show(doc) {
        document = doc;
        if (all.length === 0)
            all = doc.languages();
        search.text = "";
        open();
    }
    function pick(name) {
        document.language = name;
        close();
    }

    title: qsTr("Language")
    icon: "code"
    width: Math.min(parent ? parent.width - 48 : 460, 460)

    onOpened: {
        search.focusInput();
        const i = shown.findIndex(l => l.name === document.language);
        list.positionViewAtIndex(Math.max(0, i), ListView.Center);
        list.currentIndex = i;
    }

    FTextField {
        id: search
        Layout.fillWidth: true
        icon: "search"
        placeholder: qsTr("Search languages")
        clearable: true
        onEdited: list.currentIndex = 0
        onAccepted: if (root.shown.length > 0) root.pick(root.shown[Math.max(0, list.currentIndex)].name)
        onKeyPressed: event => {
            if (event.key === Qt.Key_Down) {
                list.incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                list.decrementCurrentIndex();
                event.accepted = true;
            }
        }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: 340
        clip: true
        model: root.shown
        spacing: 2
        highlightMoveDuration: Theme.durShort
        ScrollBar.vertical: FScrollBar {}

        SmoothWheel {
            view: list
        }

        delegate: Rectangle {
            id: item
            required property var modelData
            required property int index
            readonly property bool chosen: root.document && root.document.language === modelData.name
            width: list.width
            height: 42
            radius: chosen ? Theme.rMd : height / 2
            color: chosen ? Theme.accentContainer : ListView.isCurrentItem ? Theme.alpha(Theme.text, 0.07) : "transparent"
            Behavior on color { CAnim { duration: Theme.durShort } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10
                FText {
                    Layout.fillWidth: true
                    text: item.modelData.label
                    font.weight: item.chosen ? Font.DemiBold : Font.Normal
                    color: item.chosen ? Theme.textOnContainer : Theme.text
                    elide: Text.ElideRight
                }
                FText {
                    text: item.modelData.section
                    dim: !item.chosen
                    color: item.chosen ? Theme.textOnContainer : Theme.textDim
                    font.pixelSize: Theme.fsXs
                }
                FIcon {
                    visible: item.chosen
                    icon: "check"
                    size: 18
                    color: Theme.textOnContainer
                }
            }
            StateLayer {
                onClicked: root.pick(item.modelData.name)
            }
        }
    }

    actions: [
        FButton {
            text: qsTr("Cancel")
            variant: "text"
            onClicked: root.close()
        }
    ]
}
