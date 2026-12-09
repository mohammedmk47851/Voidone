import QtQuick
import QtQuick.Controls

/*
  Base modal. Header with title/subtitle and a close button, scrollable body,
  Escape to dismiss. Actions live at the end of the body so every dialog has the
  same reading order and nothing is pinned off-screen.
*/
Popup {
    id: popup

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property int preferredWidth: 680
    property int maxBodyHeight: 520

    default property alias content: body.data

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    padding: 0
    parent: Overlay.overlay
    width: Math.min(preferredWidth, parent ? parent.width - 48 : preferredWidth)
    height: Math.min(header.height + 1 + Math.min(body.implicitHeight + 2 * Theme.space.xl,
                                                  maxBodyHeight),
                     parent ? parent.height - 48 : 99999)
    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: parent ? Math.round(Math.max(24, (parent.height - height) / 2)) : 0

    Overlay.modal: Rectangle {
        color: Theme.color.scrim
    }

    background: Rectangle {
        color: Theme.color.raised
        radius: Theme.radius.lg
        border.width: 1
        border.color: Theme.color.borderStrong
    }

    contentItem: Column {
        id: layout
        width: popup.availableWidth
        LayoutMirroring.enabled: Locale.rtl
        LayoutMirroring.childrenInherit: true

        Item {
            id: header
            width: layout.width
            height: popup.subtitle !== "" ? 78 : 60

            Rectangle {
                id: iconTile
                visible: popup.iconName !== ""
                width: 34
                height: 34
                radius: Theme.radius.sm
                color: Theme.color.accentSoft
                anchors.left: parent.left
                anchors.leftMargin: Theme.space.xl
                anchors.verticalCenter: parent.verticalCenter

                VoIcon {
                    anchors.centerIn: parent
                    name: popup.iconName
                    iconSize: 18
                }
            }

            Column {
                anchors.left: popup.iconName !== "" ? iconTile.right : parent.left
                anchors.leftMargin: popup.iconName !== "" ? Theme.space.md : Theme.space.xl
                anchors.right: closeButton.left
                anchors.rightMargin: Theme.space.md
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space.xxs

                Text {
                    width: parent.width
                    text: popup.title
                    elide: Text.ElideRight
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.title
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: popup.subtitle
                    elide: Text.ElideRight
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textSecondary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }
            }

            VoIconButton {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: Theme.space.md
                anchors.verticalCenter: parent.verticalCenter
                iconName: "close"
                tooltip: Locale.t("a11y.close")
                onClicked: popup.close()
            }
        }

        Rectangle {
            width: layout.width
            height: 1
            color: Theme.color.borderSubtle
        }

        Flickable {
            id: bodyScroll
            width: layout.width
            height: Math.max(0, layout.height - header.height - 1)
            contentHeight: body.implicitHeight + 2 * Theme.space.xl
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: VoScrollBar {}

            Column {
                id: body
                x: Theme.space.xl
                y: Theme.space.xl
                width: bodyScroll.width - 2 * Theme.space.xl
                spacing: Theme.space.lg
            }
        }
    }
}
