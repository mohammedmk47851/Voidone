import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  List representation of a game. Same gesture model as the tile.
*/
Item {
    id: row

    property int gameId: -1
    property string gameName: ""
    property string exePath: ""
    property string iconPath: ""
    property string platform: ""
    property bool favorite: false
    property bool hidden: false
    property int playCount: 0
    property double lastPlayed: 0
    property bool current: false

    signal selected()
    signal launchRequested()
    signal detailsRequested()
    signal favoriteToggled()
    signal hideRequested()
    signal unhideRequested()
    signal removeRequested()
    signal openFolderRequested()

    implicitWidth: 640
    implicitHeight: 64
    activeFocusOnTab: true
    Accessible.role: Accessible.ListItem
    Accessible.name: gameName
    Accessible.description: platform

    readonly property bool hovered: surfaceArea.containsMouse

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.sm
        color: row.hovered || row.current || row.activeFocus ? Theme.color.surfaceHover
                                                              : "transparent"

        Behavior on color {
            ColorAnimation { duration: Theme.motion.fast }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Theme.radius.sm
        color: "transparent"
        border.width: 2
        border.color: Theme.color.focus
        visible: row.current || row.activeFocus
    }

    MouseArea {
        id: surfaceArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true

        onClicked: function (mouse) {
            row.selected()
            if (mouse.button === Qt.RightButton)
                gameMenu.popup()
            else
                detailsTimer.restart()
        }

        onDoubleClicked: {
            detailsTimer.stop()
            row.launchRequested()
        }
    }

    Timer {
        id: detailsTimer
        interval: 220
        repeat: false
        onTriggered: row.detailsRequested()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space.sm
        anchors.rightMargin: Theme.space.md
        spacing: Theme.space.md

        Item {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 48
            Layout.alignment: Qt.AlignVCenter

            VoArtwork {
                anchors.fill: parent
                cornerRadius: 6
                name: row.gameName
                iconPath: row.iconPath
                monogramScale: 0.5
            }

            VoBadge {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -2
                visible: row.hidden
                text: VoLocale.t("card.hidden")
                tone: "warning"
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Theme.space.xxs

            Text {
                Layout.fillWidth: true
                text: row.gameName
                elide: Text.ElideRight
                maximumLineCount: 1
                font.family: Theme.type.family
                font.pixelSize: Theme.type.body
                font.weight: Theme.type.weightSemibold
                color: Theme.color.textPrimary
                horizontalAlignment: Text.AlignLeft
            }

            Text {
                Layout.fillWidth: true
                text: row.platform
                elide: Text.ElideRight
                maximumLineCount: 1
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                horizontalAlignment: Text.AlignLeft
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 140
            text: row.lastPlayed > 0
                  ? VoLocale.t("card.lastPlayed", VoUtil.relativeTime(row.lastPlayed))
                  : VoLocale.t("card.neverPlayed")
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            color: Theme.color.textSecondary
        }

        // Fixed-width action cluster: always reachable by mouse, touch and
        // keyboard without moving the metadata column.
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: Theme.space.xs

            VoIconButton {
                iconName: row.favorite ? "star-filled" : "star"
                tooltip: VoLocale.t("card.favorite")
                onClicked: row.favoriteToggled()
            }

            VoIconButton {
                iconName: "more"
                tooltip: VoLocale.t("card.more")
                onClicked: gameMenu.popup()
            }

            VoButton {
                variant: "primary"
                size: "sm"
                iconName: "play-dark"
                text: VoLocale.t("card.play")
                onClicked: row.launchRequested()
            }
        }
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            row.launchRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_Space) {
            row.detailsRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_F) {
            row.favoriteToggled()
            event.accepted = true
        }
    }

    VoGameMenu {
        id: gameMenu
        gameName: row.gameName
        favorite: row.favorite
        hidden: row.hidden
        onLaunchRequested: row.launchRequested()
        onDetailsRequested: row.detailsRequested()
        onFavoriteToggled: row.favoriteToggled()
        onHideRequested: row.hideRequested()
        onUnhideRequested: row.unhideRequested()
        onOpenFolderRequested: row.openFolderRequested()
        onRemoveRequested: row.removeRequested()
    }
}
