import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  One transient message. Errors stay longer, can wrap to three lines, and can
  carry a single action (for example "Undo").
*/
Rectangle {
    id: toast

    property string message: ""
    property string kind: "info"                 // info | success | error
    property string actionLabel: ""
    property int duration: kind === "error" ? 6000 : 3200

    signal actionTriggered()
    signal dismissed()

    width: parent ? parent.width : 480
    height: content.implicitHeight + 2 * Theme.space.md
    radius: Theme.radius.sm
    color: Theme.color.raised
    border.width: 1
    border.color: kind === "error" ? Theme.color.danger : Theme.color.borderSubtle

    readonly property color accentColor: kind === "error"
                                         ? Theme.color.danger
                                         : (kind === "success" ? Theme.color.success
                                                               : Theme.color.accent)

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.space.md
        spacing: Theme.space.sm

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: 8
            height: 8
            radius: 4
            color: toast.accentColor
        }

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: toast.message
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            color: Theme.color.textPrimary
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }

        VoButton {
            Layout.alignment: Qt.AlignVCenter
            visible: toast.actionLabel !== ""
            variant: "ghost"
            size: "sm"
            text: toast.actionLabel
            onClicked: toast.actionTriggered()
        }

        VoIconButton {
            Layout.alignment: Qt.AlignVCenter
            iconName: "close"
            tooltip: Locale.t("toast.dismiss")
            boxSize: 28
            iconSize: 14
            onClicked: toast.dismissed()
        }
    }

    HoverHandler {
        id: hover
    }

    Timer {
        interval: toast.duration
        running: toast.visible && !hover.hovered
        repeat: false
        onTriggered: toast.dismissed()
    }

    Accessible.role: Accessible.AlertMessage
    Accessible.name: toast.message
}
