import QtQuick
import QtQuick.Controls

/*
  Toggle with a label and an optional explanation. Built on Switch so keyboard
  activation and accessibility come from the platform control.
*/
Switch {
    id: control

    property string label: ""
    property string description: ""

    implicitHeight: Math.max(28, contentItem.implicitHeight)
    leftPadding: 0
    rightPadding: 0
    spacing: Theme.space.md
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: Theme.type.family
    font.pixelSize: Theme.type.body
    Accessible.name: label
    Accessible.description: description

    indicator: Rectangle {
        implicitWidth: 44
        implicitHeight: 24
        radius: 12
        x: control.mirrored ? control.width - width - control.rightPadding
                            : control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        color: control.checked ? Theme.color.accent : Theme.color.borderStrong
        border.width: 1
        border.color: control.checked ? Theme.color.accent : Theme.color.borderSubtle

        Behavior on color {
            ColorAnimation { duration: Theme.motion.fast }
        }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            y: 3
            x: control.checked ? parent.width - width - 3 : 3
            color: control.checked ? Theme.color.textOnAccent : Theme.color.textSecondary

            Behavior on x {
                NumberAnimation {
                    duration: Theme.motion.fast
                    easing.type: Theme.motion.easing
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: parent.radius + 4
            color: "transparent"
            border.width: 2
            border.color: Theme.color.focus
            visible: control.visualFocus
        }
    }

    contentItem: Item {
        implicitWidth: labelColumn.implicitWidth
                       + (control.indicator ? control.indicator.width + control.spacing : 0)
        implicitHeight: labelColumn.implicitHeight

        Column {
            id: labelColumn
            x: control.mirrored ? 0
                                : (control.indicator ? control.indicator.width + control.spacing : 0)
            width: parent.width - (control.indicator ? control.indicator.width + control.spacing : 0)
            spacing: Theme.space.xxs

            Text {
                width: parent.width
                text: control.label
                visible: text !== ""
                font.family: Theme.type.family
                font.pixelSize: Theme.type.body
                font.weight: Theme.type.weightSemibold
                color: Theme.color.textPrimary
                horizontalAlignment: Text.AlignLeft
            }

            Text {
                width: parent.width
                text: control.description
                visible: text !== ""
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignLeft
            }
        }
    }
}
