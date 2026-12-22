import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Label/value pair used by Settings and Game details. Values elide in the middle
  because paths matter at both ends; the full value is available as a tooltip.
*/
RowLayout {
    id: row

    property string label: ""
    property string value: ""
    property int labelWidth: 150

    default property alias trailing: trailingRow.data

    implicitWidth: 420
    implicitHeight: Math.max(labelText.implicitHeight,
                             valueText.implicitHeight,
                             trailingRow.implicitHeight) + 2 * Theme.space.sm
    spacing: Theme.space.md

    Text {
        id: labelText
        Layout.preferredWidth: row.labelWidth
        Layout.alignment: Qt.AlignVCenter
        text: row.label
        elide: Text.ElideRight
        font.family: Theme.type.family
        font.pixelSize: Theme.type.caption
        color: Theme.color.textSecondary
        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
    }

    Text {
        id: valueText
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        text: row.value
        elide: Text.ElideMiddle
        maximumLineCount: 1
        font.family: Theme.type.family
        font.pixelSize: Theme.type.body
        color: Theme.color.textPrimary
        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft

        HoverHandler {
            id: valueHover
        }

        ToolTip.visible: valueHover.hovered && row.value !== ""
        ToolTip.delay: 500
        ToolTip.text: row.value
    }

    Row {
        id: trailingRow
        Layout.alignment: Qt.AlignVCenter
        spacing: Theme.space.xs
    }
}
