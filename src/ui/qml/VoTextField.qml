import QtQuick
import QtQuick.Controls

/*
  Labelled text input with helper/error text. The label lives outside the box so
  the placeholder can stay a hint instead of a fake label.
*/
Item {
    id: field

    property string label: ""
    property string accessibleName: ""
    property string placeholder: ""
    property string helper: ""
    property string error: ""
    property alias text: input.text
    property alias readOnly: input.readOnly
    property alias echoMode: input.echoMode
    property alias inputMethodHints: input.inputMethodHints
    property alias maximumLength: input.maximumLength

    signal edited()
    signal accepted()
    signal escapePressed()

    implicitWidth: 280
    implicitHeight: column.implicitHeight

    function forceFocus() {
        input.forceActiveFocus()
    }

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
            horizontalAlignment: Text.AlignLeft
        }

        TextField {
            id: input
            width: parent.width
            height: Theme.size.controlMd
            leftPadding: Theme.space.md
            rightPadding: Theme.space.md
            color: Theme.color.textPrimary
            placeholderText: field.placeholder
            placeholderTextColor: Theme.color.textTertiary
            selectionColor: Theme.color.accent
            selectedTextColor: Theme.color.textOnAccent
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            horizontalAlignment: Text.AlignLeft
            selectByMouse: true
            focusPolicy: Qt.StrongFocus
            Accessible.name: field.label !== ""
                            ? field.label
                            : (field.accessibleName !== "" ? field.accessibleName
                                                           : field.placeholder)

            onTextEdited: field.edited()
            onAccepted: field.accepted()
            Keys.onEscapePressed: function (event) {
                field.escapePressed()
                event.accepted = true
            }

            background: Rectangle {
                radius: Theme.radius.sm
                color: Theme.color.inset
                border.width: input.activeFocus ? 2 : 1
                border.color: field.error !== ""
                              ? Theme.color.danger
                              : (input.activeFocus
                                 ? Theme.color.focus
                                 : (input.hovered ? Theme.color.borderStrong
                                                  : Theme.color.borderSubtle))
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
            horizontalAlignment: Text.AlignLeft
        }
    }
}
