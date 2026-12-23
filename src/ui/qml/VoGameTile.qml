import QtQuick
import QtQuick.Controls

/*
  Library tile.

  Single click opens details after the double-click interval; double click
  launches. The delay is what makes both gestures usable on the same target.
  Keyboard: Enter launches, Space opens details, F toggles favourite.
*/
Item {
    id: tile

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

    implicitWidth: 172
    implicitHeight: 300
    activeFocusOnTab: true
    Accessible.role: Accessible.ListItem
    Accessible.name: gameName
    Accessible.description: platform

    readonly property bool hovered: surfaceArea.containsMouse

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.md
        color: tile.hovered || tile.current || tile.activeFocus ? Theme.color.surfaceHover
                                                                 : "transparent"

        Behavior on color {
            ColorAnimation { duration: Theme.motion.fast }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Theme.radius.md
        color: "transparent"
        border.width: 2
        border.color: Theme.color.focus
        visible: tile.current || tile.activeFocus
    }

    MouseArea {
        id: surfaceArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true

        onClicked: function (mouse) {
            tile.selected()
            if (mouse.button === Qt.RightButton) {
                gameMenu.popup()
            } else {
                detailsTimer.restart()
            }
        }

        onDoubleClicked: {
            detailsTimer.stop()
            tile.launchRequested()
        }
    }

    Timer {
        id: detailsTimer
        interval: 220
        repeat: false
        onTriggered: tile.detailsRequested()
    }

    Item {
        id: artBox
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 12
        height: 232

        VoArtwork {
            anchors.fill: parent
            name: tile.gameName
            iconPath: tile.iconPath
            cornerRadius: Theme.radius.md
        }

        VoIconButton {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 4
            iconName: "more"
            tooltip: VoLocale.t("card.more")
            visible: tile.hovered || tile.activeFocus
            onClicked: gameMenu.popup()
        }

        VoIconButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            iconName: tile.favorite ? "star-filled" : "star"
            tooltip: VoLocale.t("card.favorite")
            visible: tile.favorite || tile.hovered || tile.activeFocus
            onClicked: tile.favoriteToggled()
        }

        VoBadge {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Theme.space.sm
            visible: tile.hidden
            text: VoLocale.t("card.hidden")
            tone: "warning"
        }

        VoButton {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.space.sm
            visible: tile.hovered || tile.activeFocus
            variant: "primary"
            size: "sm"
            iconName: "play-dark"
            text: VoLocale.t("card.play")
            onClicked: tile.launchRequested()
        }
    }

    Text {
        id: titleText
        anchors.top: artBox.bottom
        anchors.topMargin: Theme.space.sm
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        text: tile.gameName
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Theme.type.family
        font.pixelSize: Theme.type.subtitle
        font.weight: Theme.type.weightSemibold
        color: Theme.color.textPrimary
        horizontalAlignment: Text.AlignLeft
    }

    Text {
        anchors.top: titleText.bottom
        anchors.topMargin: Theme.space.xxs
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        text: {
            var parts = []
            if (tile.platform !== "")
                parts.push(tile.platform)
            parts.push(tile.lastPlayed > 0
                       ? VoUtil.relativeTime(tile.lastPlayed)
                       : VoLocale.t("card.neverPlayed"))
            return parts.join(" · ")
        }
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Theme.type.family
        font.pixelSize: Theme.type.caption
        color: Theme.color.textSecondary
        horizontalAlignment: Text.AlignLeft
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            tile.launchRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_Space) {
            tile.detailsRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_F) {
            tile.favoriteToggled()
            event.accepted = true
        }
    }

    VoGameMenu {
        id: gameMenu
        gameName: tile.gameName
        favorite: tile.favorite
        hidden: tile.hidden
        onLaunchRequested: tile.launchRequested()
        onDetailsRequested: tile.detailsRequested()
        onFavoriteToggled: tile.favoriteToggled()
        onHideRequested: tile.hideRequested()
        onUnhideRequested: tile.unhideRequested()
        onOpenFolderRequested: tile.openFolderRequested()
        onRemoveRequested: tile.removeRequested()
    }
}
