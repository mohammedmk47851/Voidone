import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

/*
  A filesystem path with an explicit Browse action. The path is never inferred:
  the user always sees exactly which folder will be read or written.
*/
Item {
    id: field

    property string label: ""
    property string path: ""
    property string placeholder: ""
    property string helper: ""
    property string error: ""

    signal pathEdited(string value)
    signal pathChosen(string value)

    implicitWidth: 320
    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: Theme.space.xs

        Text {
            width: parent.width
            visible: field.label !== ""
            text: field.label
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textSecondary
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }

        Item {
            width: parent.width
            height: Math.max(input.implicitHeight, browse.implicitHeight)

            VoTextField {
                id: input
                width: parent.width - browse.width - Theme.space.sm
                placeholder: field.placeholder
                text: field.path
                onEdited: field.pathEdited(text)
            }

            VoButton {
                id: browse
                anchors.top: parent.top
                anchors.right: parent.right
                text: Locale.t("action.browse")
                onClicked: dialog.open()
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: field.error !== "" ? field.error : field.helper
            color: field.error !== "" ? Theme.color.danger : Theme.color.textTertiary
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            wrapMode: Text.WordWrap
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }
    }

    onPathChanged: {
        if (input.text !== path)
            input.text = path
    }

    FolderDialog {
        id: dialog
        title: field.label
        onAccepted: field.pathChosen(VoUtil.toLocalPath(selectedFolder))
    }
}
