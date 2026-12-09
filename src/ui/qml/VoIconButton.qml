import QtQuick
import QtQuick.Controls

/*
  Square icon-only control. Always carries an accessible name and a tooltip,
  because an icon alone is not a label.
*/
Button {
    id: control

    property string iconName: ""
    property string tooltip: ""
    property string tone: "default"      // default | accent | danger
    property bool toggle: false
    property bool selected: false
    property int iconSize: 18
    property int boxSize: 32

    implicitWidth: boxSize
    implicitHeight: boxSize
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: tooltip
    Accessible.checkable: toggle
    Accessible.checked: toggle && selected

    background: Rectangle {
        radius: Theme.radius.sm
        color: control.selected
               ? Theme.color.accentSoft
               : (control.down ? Theme.color.ghostPressed
                               : (control.hovered ? Theme.color.ghostHover : "transparent"))
        border.width: control.selected ? 1 : 0
        border.color: Theme.color.accent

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
        VoIcon {
            anchors.centerIn: parent
            name: control.iconName
            iconSize: control.iconSize
            opacity: control.tone === "accent"
                     ? 1.0
                     : (control.enabled ? (control.hovered ? 1.0 : 0.8) : 0.4)
        }
    }

    ToolTip.visible: control.hovered && control.tooltip !== ""
    ToolTip.delay: 500
    ToolTip.text: control.tooltip
}
