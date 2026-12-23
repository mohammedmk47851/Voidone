import QtQuick
import QtQuick.Controls

/*
  Styled entry for every context menu. Explicitly typed instead of relying on
  Menu.delegate, which only applies to menu items generated from plain data.
*/
MenuItem {
    id: item

    implicitHeight: 34

    contentItem: Text {
        text: item.text
        leftPadding: Theme.space.sm
        rightPadding: Theme.space.sm
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        font.family: Theme.type.family
        font.pixelSize: Theme.type.body
        color: item.enabled
               ? (item.highlighted ? Theme.color.textPrimary : Theme.color.textSecondary)
               : Theme.color.textTertiary
        horizontalAlignment: VoLocale.rtl ? Text.AlignRight : Text.AlignLeft
    }

    background: Rectangle {
        radius: 6
        color: item.highlighted ? Theme.color.surfaceHover : "transparent"
    }
}
