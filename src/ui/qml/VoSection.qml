import QtQuick

/*
  Titled card used by Save protection and Settings. Content goes into the
  default property, so callers write plain QML inside.
*/
Rectangle {
    id: section

    property string title: ""
    property string description: ""

    default property alias content: body.data

    implicitWidth: 400
    implicitHeight: layout.implicitHeight + 2 * Theme.space.xl
    radius: Theme.radius.lg
    color: Theme.color.surface
    border.width: 1
    border.color: Theme.color.borderSubtle

    Column {
        id: layout
        x: Theme.space.xl
        y: Theme.space.xl
        width: parent.width - 2 * Theme.space.xl
        spacing: Theme.space.md

        Text {
            width: parent.width
            visible: text !== ""
            text: section.title
            font.family: Theme.type.family
            font.pixelSize: Theme.type.subtitle
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textPrimary
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: section.description
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            color: Theme.color.textSecondary
            wrapMode: Text.WordWrap
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }

        Column {
            id: body
            width: parent.width
            spacing: Theme.space.md
        }
    }
}
