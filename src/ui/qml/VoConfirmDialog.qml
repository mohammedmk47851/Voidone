import QtQuick
import QtQuick.Controls

/*
  Destructive and high-impact confirmation. The confirm button always names the
  action ("Hide game"), never "OK".
*/
VoDialog {
    id: dialog

    property string message: ""
    property string confirmText: ""
    property bool destructive: true
    property bool busy: false

    signal confirmed()

    preferredWidth: 480
    maxBodyHeight: 320
    iconName: destructive ? "alert" : "info"

    Column {
        width: parent.width
        spacing: Theme.space.lg

        Text {
            width: parent.width
            text: dialog.message
            wrapMode: Text.WordWrap
            lineHeight: Theme.type.lineBody
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            color: Theme.color.textSecondary
            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
        }

        Item {
            width: parent.width
            height: actions.height

            Row {
                id: actions
                anchors.right: parent.right
                spacing: Theme.space.sm

                VoButton {
                    text: Locale.t("action.cancel")
                    onClicked: dialog.close()
                }

                VoButton {
                    text: dialog.confirmText
                    variant: dialog.destructive ? "danger" : "primary"
                    enabled: !dialog.busy
                    onClicked: dialog.confirmed()
                }
            }
        }
    }
}
