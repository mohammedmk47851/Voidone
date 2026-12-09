import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Rail destination. Selected state is a tinted surface plus a leading accent bar,
  never colour alone on the text. Selection is owned by the caller so it cannot
  drift out of sync with the current page.
*/
Button {
    id: control

    property string iconName: ""
    property string label: ""
    property bool compact: false
    property bool selected: false

    implicitWidth: compact ? 48 : 204
    implicitHeight: 44
    padding: 0
    leftPadding: compact ? 0 : Theme.space.md
    rightPadding: compact ? 0 : Theme.space.sm
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.checkable: true
    Accessible.checked: selected

    background: Rectangle {
        radius: Theme.radius.sm
        color: control.selected
               ? Theme.color.accentSoft
               : (control.hovered ? Theme.color.ghostHover : "transparent")

        Behavior on color {
            ColorAnimation { duration: Theme.motion.fast }
        }

        Rectangle {
            visible: control.selected
            width: 3
            height: 18
            radius: 2
            color: Theme.color.accent
            x: Locale.rtl ? parent.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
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

    contentItem: RowLayout {
        spacing: Theme.space.md
        layoutDirection: Locale.rtl ? Qt.RightToLeft : Qt.LeftToRight

        VoIcon {
            Layout.alignment: control.compact ? Qt.AlignHCenter : Qt.AlignVCenter
            Layout.preferredWidth: Theme.size.iconMd
            name: control.iconName
            iconSize: Theme.size.iconMd
            opacity: control.selected ? 1.0 : 0.7
        }

        Text {
            visible: !control.compact
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: control.label
            elide: Text.ElideRight
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            font.weight: control.selected ? Theme.type.weightSemibold : Theme.type.weightRegular
            color: control.selected ? Theme.color.textPrimary : Theme.color.textSecondary
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }
    }

    ToolTip.visible: control.compact && control.hovered
    ToolTip.delay: 400
    ToolTip.text: control.label
}
