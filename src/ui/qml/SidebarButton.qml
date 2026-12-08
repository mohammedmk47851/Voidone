import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: button

    property string voLabel: ""
    property bool voSelected: false
    property bool compact: false
    property url iconSource: ""

    implicitWidth: 200
    implicitHeight: 46
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    // Padding (not anchors) positions the content: the control owns the
    // geometry of its background and contentItem.
    topPadding: 0
    bottomPadding: 0
    leftPadding: compact ? Math.max(0, (width - 20) / 2) : 16
    rightPadding: compact ? Math.max(0, (width - 20) / 2) : 14

    Accessible.name: voLabel

    background: Rectangle {
        radius: 11
        color: button.voSelected ? "#00e5ff12" : (button.hovered ? "#101a24" : "transparent")
        border.width: button.voSelected || button.visualFocus ? 1 : 0
        border.color: button.voSelected ? "#00e5ff35" : "#00e5ff66"

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: RowLayout {
        spacing: 12

        Image {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            Layout.alignment: Qt.AlignVCenter
            source: button.iconSource
            sourceSize: Qt.size(40, 40)
            opacity: button.voSelected ? 1 : 0.65
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        Text {
            visible: !button.compact
            Layout.fillWidth: true
            text: button.voLabel
            color: button.voSelected ? "#eaf8fc" : "#74889c"
            font.pixelSize: 12
            font.bold: button.voSelected
            elide: Text.ElideRight

            Behavior on color { ColorAnimation { duration: 140 } }
        }

        Rectangle {
            visible: !button.compact && button.voSelected
            Layout.preferredWidth: 4
            Layout.preferredHeight: 18
            radius: 2
            color: "#00e5ff"
        }
    }

    ToolTip.visible: compact && hovered
    ToolTip.text: voLabel
    ToolTip.delay: 500
}
