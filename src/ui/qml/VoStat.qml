import QtQuick

/*
  A number that is always real. No decorative statistics: callers must pass a
  value derived from the database or the backup manager.
*/
Item {
    id: stat

    property string label: ""
    property string value: ""
    property string hint: ""

    implicitWidth: Math.max(valueText.implicitWidth,
                            labelText.implicitWidth,
                            hintText.implicitWidth)
    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: Theme.space.xxs

        Text {
            id: valueText
            width: parent.width
            text: stat.value
            font.family: Theme.type.family
            font.pixelSize: Theme.type.title
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textPrimary
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
        }

        Text {
            id: labelText
            width: parent.width
            text: stat.label
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            color: Theme.color.textSecondary
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
        }

        Text {
            id: hintText
            width: parent.width
            visible: text !== ""
            text: stat.hint
            font.family: Theme.type.family
            font.pixelSize: Theme.type.micro
            color: Theme.color.textTertiary
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
        }
    }
}
