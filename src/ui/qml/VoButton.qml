import QtQuick
import QtQuick.Controls

/*
  The only button in the product.

  variant: primary | secondary | ghost | danger
  size:    sm | md

  Exactly one primary button per view. Focus is always visible; disabled state
  never relies on colour alone (it also drops opacity).
*/
Button {
    id: control

    property string variant: "secondary"
    property string size: "md"
    property string iconName: ""

    readonly property bool isPrimary: variant === "primary"
    readonly property bool isDanger: variant === "danger"
    readonly property bool isGhost: variant === "ghost"
    readonly property int controlHeight: size === "sm"
                                            ? Theme.size.controlSm
                                            : Theme.size.controlMd

    implicitHeight: controlHeight
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    leftPadding: Theme.space.lg
    rightPadding: Theme.space.lg
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: Theme.type.family
    font.pixelSize: Theme.type.body
    font.weight: Theme.type.weightSemibold
    opacity: enabled ? 1.0 : 0.42
    Accessible.role: Accessible.Button
    Accessible.name: text

    background: Rectangle {
        implicitWidth: 88
        implicitHeight: control.controlHeight
        radius: Theme.radius.sm
        color: {
            if (control.isPrimary) {
                if (control.down) return Theme.color.accentPressed
                if (control.hovered) return Theme.color.accentHover
                return Theme.color.accent
            }
            if (control.isDanger) {
                if (control.hovered) return Theme.color.dangerHover
                return Theme.color.danger
            }
            if (control.isGhost) {
                if (control.down) return Theme.color.ghostPressed
                if (control.hovered) return Theme.color.ghostHover
                return "transparent"
            }
            if (control.down) return Theme.color.inset
            if (control.hovered) return Theme.color.surfaceHover
            return Theme.color.raised
        }
        border.width: (control.isPrimary || control.isDanger || control.isGhost) ? 0 : 1
        border.color: (control.hovered || control.visualFocus)
                      ? Theme.color.borderStrong
                      : Theme.color.borderSubtle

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
            visible: control.visualFocus
        }
    }

    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Theme.space.sm

            VoIcon {
                name: control.iconName
                iconSize: Theme.size.iconSm
                visible: control.iconName !== ""
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: control.text
                visible: text !== ""
                font.family: Theme.type.family
                font.pixelSize: Theme.type.body
                font.weight: Theme.type.weightSemibold
                color: {
                    if (!control.enabled)
                        return Theme.color.textTertiary
                    if (control.isPrimary || control.isDanger)
                        return Theme.color.textOnAccent
                    if (control.isGhost)
                        return control.hovered ? Theme.color.textPrimary
                                               : Theme.color.textSecondary
                    return Theme.color.textPrimary
                }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
