import QtQuick

/*
  A number that is always real. No decorative statistics: callers must pass a
  value derived from the database or the backup manager.
*/
Column {
    id: stat

    property string label: ""
    property string value: ""
    property string hint: ""

    spacing: Theme.space.xxs

    Text {
        width: stat.width
        text: stat.value
        font.family: Theme.type.family
        font.pixelSize: Theme.type.title
        font.weight: Theme.type.weightSemibold
        color: Theme.color.textPrimary
        elide: Text.ElideRight
        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
    }

    Text {
        width: stat.width
        text: stat.label
        font.family: Theme.type.family
        font.pixelSize: Theme.type.caption
        color: Theme.color.textSecondary
        elide: Text.ElideRight
        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
    }

    Text {
        width: stat.width
        visible: text !== ""
        text: stat.hint
        font.family: Theme.type.family
        font.pixelSize: Theme.type.micro
        color: Theme.color.textTertiary
        elide: Text.ElideRight
        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
    }
}
