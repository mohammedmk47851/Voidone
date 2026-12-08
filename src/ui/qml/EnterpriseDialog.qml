import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Modal confirmation popup.
//
//   confirm.openDialog(qsTr("Restore backup?"), qsTr("..."))
//   confirm.openDialog(title, text, qsTr("Restore"), true)   // destructive style
//
// Emits confirmed() or cancelled() exactly once per opening.
Popup {
    id: root

    modal: true
    focus: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(420, Overlay.overlay ? Overlay.overlay.width - 40 : 420)
    padding: 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property string titleText: ""
    property string descText: ""
    property string confirmText: qsTr("Confirm")
    property bool destructive: false

    signal confirmed()
    signal cancelled()

    property bool _accepted: false

    function openDialog(title, description, confirmLabel, isDestructive) {
        titleText = title !== undefined ? title : ""
        descText = description !== undefined ? description : ""
        confirmText = (confirmLabel !== undefined && confirmLabel.length > 0) ? confirmLabel : qsTr("Confirm")
        destructive = isDestructive === true
        _accepted = false
        open()
    }

    onClosed: {
        if (!_accepted)
            cancelled()
        _accepted = false
    }

    Overlay.modal: Rectangle { color: "#b3050709" }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 }
    }

    background: Rectangle {
        radius: 16
        color: "#0d121b"
        border.width: 1
        border.color: root.destructive ? "#ff5f7066" : "#233143"

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 3
            radius: 2
            color: root.destructive ? "#ff5f70" : "#00e5ff"
        }
    }

    contentItem: ColumnLayout {
        spacing: 12

        Text {
            Layout.fillWidth: true
            text: root.titleText
            color: "#f4f8fb"
            font.pixelSize: 17
            font.bold: true
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            text: root.descText
            color: "#8ea1b4"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            lineHeight: 1.15
        }

        Item { Layout.preferredHeight: 6 }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Item { Layout.fillWidth: true }

            Button {
                id: cancelButton
                hoverEnabled: true
                implicitHeight: 38
                leftPadding: 18
                rightPadding: 18
                text: qsTr("Cancel")
                onClicked: root.close()
                background: Rectangle {
                    radius: 10
                    color: cancelButton.down ? "#16222e" : (cancelButton.hovered ? "#14202c" : "#101a24")
                    border.color: "#263a4c"
                }
                contentItem: Text {
                    text: cancelButton.text
                    color: "#e9f2f8"
                    font.pixelSize: 12
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Button {
                id: okButton
                hoverEnabled: true
                implicitHeight: 38
                leftPadding: 18
                rightPadding: 18
                text: root.confirmText
                onClicked: {
                    root._accepted = true
                    root.close()
                    root.confirmed()
                }
                background: Rectangle {
                    radius: 10
                    color: root.destructive
                           ? (okButton.down ? "#d94557" : (okButton.hovered ? "#ff7685" : "#ff5f70"))
                           : (okButton.down ? "#00b8ce" : (okButton.hovered ? "#19eaff" : "#00e5ff"))
                }
                contentItem: Text {
                    text: okButton.text
                    color: root.destructive ? "#1a0509" : "#041015"
                    font.pixelSize: 12
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
