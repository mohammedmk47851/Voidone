import QtQuick
import QtQuick.Controls

/*
  Small selectable label used for filters, tabs and sort presets.

  Selection is owned by the caller: the control only reports clicks, so a chip
  can never disagree with the state it represents.
*/
Button {
    id: chip

    property bool selected: false

    implicitHeight: 30
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding, 44)
    leftPadding: Theme.space.md
    rightPadding: Theme.space.md
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: Theme.type.family
    font.pixelSize: Theme.type.caption
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: true
    Accessible.checked: selected

    background: Rectangle {
        radius: Theme.radius.pill
        color: chip.selected
               ? Theme.color.accentSoft
               : (chip.down ? Theme.color.ghostPressed
                            : (chip.hovered ? Theme.color.ghostHover : "transparent"))
        border.width: 1
        border.color: chip.selected ? Theme.color.accent
                                    : (chip.hovered ? Theme.color.borderStrong
                                                    : Theme.color.borderSubtle)

        Behavior on color {
            ColorAnimation { duration: Theme.motion.fast }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            color: "transparent"
            border.width: 2
            border.color: Theme.color.focus
            visible: chip.visualFocus
        }
    }

    contentItem: Text {
        text: chip.text
        font.family: Theme.type.family
        font.pixelSize: Theme.type.caption
        font.weight: chip.selected ? Theme.type.weightSemibold : Theme.type.weightRegular
        color: chip.selected ? Theme.color.accent : Theme.color.textSecondary
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
