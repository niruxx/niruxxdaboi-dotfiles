import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Flamenco.Edit

// Reusable dialogs: ask for a value, confirm something, save unsaved changes.
Item {
    id: root

    readonly property bool anyOpen: promptDialog.visible || confirmDialog.visible || unsavedDialog.visible

    // opts: { title, icon, text, hint, confirm, selectBase, accept: value => "" | error }
    function prompt(opts) {
        promptDialog.opts = opts;
        promptDialog.title = opts.title;
        promptDialog.icon = opts.icon ?? "edit";
        promptDialog.error = "";
        promptField.text = opts.text ?? "";
        promptDialog.open();
    }

    // opts: { title, message, icon, confirm, danger, accept: () => {} }
    function confirm(opts) {
        confirmDialog.opts = opts;
        confirmDialog.title = opts.title;
        confirmDialog.message = opts.message ?? "";
        confirmDialog.icon = opts.icon ?? "help";
        confirmDialog.iconColor = opts.danger ? Theme.error : Theme.accent;
        confirmDialog.open();
    }

    // opts: { name, more, save: () => {}, discard: () => {} }; cancel does nothing
    function unsaved(opts) {
        unsavedDialog.opts = opts;
        unsavedDialog.open();
    }

    FDialog {
        id: promptDialog
        property var opts: ({})
        property string error: ""

        function submit() {
            const err = opts.accept(promptField.text);
            if (err) {
                error = err;
                shake.restart();
            } else {
                close();
            }
        }

        onOpened: {
            promptField.focusInput();
            const t = promptField.text;
            const dot = t.lastIndexOf(".");
            if (opts.selectBase && dot > 0)
                promptField.input.select(0, dot);
            else
                promptField.input.selectAll();
        }

        FTextField {
            id: promptField
            Layout.fillWidth: true
            border.color: promptDialog.error ? Theme.error : input.activeFocus ? Theme.accent : Theme.border
            onAccepted: promptDialog.submit()
            onEdited: promptDialog.error = ""
            transform: Translate { id: shakeT }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeT; property: "x"; to: 8; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: -8; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: 4; duration: 60 }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 60 }
            }
        }
        FText {
            visible: text !== ""
            Layout.fillWidth: true
            text: promptDialog.error || (promptDialog.opts.hint ?? "")
            color: promptDialog.error ? Theme.error : Theme.textDim
            font.pixelSize: Theme.fsSm
            wrapMode: Text.Wrap
        }

        actions: [
            FButton {
                text: qsTr("Cancel")
                variant: "text"
                onClicked: promptDialog.close()
            },
            FButton {
                text: promptDialog.opts.confirm ?? qsTr("OK")
                disabled: promptField.text.trim() === ""
                onClicked: promptDialog.submit()
            }
        ]
    }

    FDialog {
        id: confirmDialog
        property var opts: ({})

        onOpened: confirmButton.forceActiveFocus()

        actions: [
            FButton {
                text: qsTr("Cancel")
                variant: "text"
                onClicked: confirmDialog.close()
            },
            FButton {
                id: confirmButton
                text: confirmDialog.opts.confirm ?? qsTr("OK")
                variant: confirmDialog.opts.danger ? "danger" : "filled"
                onClicked: {
                    confirmDialog.close();
                    confirmDialog.opts.accept();
                }
            }
        ]
    }

    FDialog {
        id: unsavedDialog
        property var opts: ({})
        title: qsTr("Save changes to “%1”?").arg(opts.name ?? "")
        message: (opts.more ?? 0) > 0
            ? qsTr("Your changes are lost if you don't save them. %n more document(s) after this one.", "", opts.more)
            : qsTr("Your changes are lost if you don't save them.")
        icon: "save"
        width: Math.min(parent ? parent.width - 48 : 460, 460)

        onOpened: saveButton.forceActiveFocus()

        actions: [
            FButton {
                text: qsTr("Don't save")
                variant: "text"
                fg: Theme.error
                onClicked: {
                    unsavedDialog.close();
                    unsavedDialog.opts.discard();
                }
            },
            FButton {
                text: qsTr("Cancel")
                variant: "tonal"
                onClicked: unsavedDialog.close()
            },
            FButton {
                id: saveButton
                text: qsTr("Save")
                icon: "save"
                onClicked: {
                    unsavedDialog.close();
                    unsavedDialog.opts.save();
                }
            }
        ]
    }
}
