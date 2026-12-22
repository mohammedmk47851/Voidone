import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Home: resume, orient, and reach the two things that matter — the library and
  save protection. Every number shown here comes from the database or the backup
  manager; nothing is decorative.
*/
Item {
    id: page

    property var recentGames: []
    property string lastBackupLabel: ""

    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null
    readonly property bool hasBackupManager: typeof saveBackupManager !== "undefined"
                                            && saveBackupManager !== null
    readonly property bool backupConfigured: BackupSettings.backupDir !== ""
    readonly property int totalGames: hasModel ? gameModel.totalCount : 0
    readonly property int favoriteGames: hasModel ? gameModel.favoriteCount : 0
    readonly property bool hasRecent: recentGames.length > 0

    signal addGameRequested()
    signal scanRequested()
    signal openLibraryRequested()
    signal openSavesRequested()
    signal launchRequested(string exePath, string name)
    signal detailsRequested(int id)
    signal favoriteToggled(int id, bool favorite)
    signal hideRequested(int id, string name)
    signal unhideRequested(int id)
    signal removeRequested(int id, string name)
    signal openFolderRequested(string path)

    function refresh() {
        if (hasModel)
            recentGames = gameModel.recentGames(4)
        else
            recentGames = []

        if (hasBackupManager && backupConfigured) {
            var latest = saveBackupManager.latestBackupPath(BackupSettings.backupDir)
            var stamp = VoUtil.backupDate(VoUtil.baseName(latest))
            lastBackupLabel = stamp ? VoUtil.dateTime(stamp.getTime() / 1000) : ""
        } else {
            lastBackupLabel = ""
        }
    }

    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

    Connections {
        target: page.hasModel ? gameModel : null
        function onRevisionChanged() { page.refresh() }
    }

    Connections {
        target: page.hasBackupManager ? saveBackupManager : null
        function onBackupCompleted(success, message) { page.refresh() }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight + Theme.space.xxl * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: VoScrollBar {}

        Column {
            id: content
            x: Math.max(Theme.space.xxl, (flick.width - width) / 2)
            y: Theme.space.xxl
            width: Math.min(flick.width - Theme.space.xxl * 2, 1120)
            spacing: Theme.space.xl

            // ---------------------------------------------------------- header
            RowLayout {
                width: parent.width
                spacing: Theme.space.md

                Column {
                    Layout.fillWidth: true
                    spacing: Theme.space.xs

                    Text {
                        text: Locale.t("nav.home")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.display
                        font.weight: Theme.type.weightSemibold
                        color: Theme.color.textPrimary
                        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                    }

                    Text {
                        text: Locale.t("app.tagline")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.body
                        color: Theme.color.textSecondary
                        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                    }
                }

                VoButton {
                    text: Locale.t("action.addGame")
                    variant: "primary"
                    onClicked: page.addGameRequested()
                }

                VoButton {
                    text: Locale.t("action.scanSteam")
                    onClicked: page.scanRequested()
                }
            }

            // ------------------------------------------------------- continue
            Rectangle {
                width: parent.width
                height: 216
                radius: Theme.radius.lg
                color: Theme.color.surface
                border.width: 1
                border.color: Theme.color.borderSubtle
                visible: page.hasRecent

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.space.xl
                    spacing: Theme.space.xl

                    VoArtwork {
                        Layout.preferredWidth: 118
                        Layout.preferredHeight: 168
                        Layout.alignment: Qt.AlignVCenter
                        name: page.hasRecent ? page.recentGames[0].name : ""
                        iconPath: page.hasRecent ? page.recentGames[0].iconPath : ""
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Theme.space.sm

                        Text {
                            text: Locale.t("home.continue").toUpperCase()
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.micro
                            font.weight: Theme.type.weightSemibold
                            font.letterSpacing: 1.2
                            color: Theme.color.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: page.hasRecent ? page.recentGames[0].name : ""
                            elide: Text.ElideRight
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.title
                            font.weight: Theme.type.weightSemibold
                            color: Theme.color.textPrimary
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }

                        Text {
                            Layout.fillWidth: true
                            text: page.hasRecent
                                  ? Locale.t("card.lastPlayed",
                                             VoUtil.relativeTime(page.recentGames[0].lastPlayed))
                                  : ""
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textSecondary
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.space.sm

                            VoButton {
                                variant: "primary"
                                iconName: "play-dark"
                                text: Locale.t("action.play")
                                onClicked: page.launchRequested(page.recentGames[0].exePath,
                                                                page.recentGames[0].name)
                            }

                            VoButton {
                                text: Locale.t("action.details")
                                onClicked: page.detailsRequested(page.recentGames[0].id)
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }
            }

            // ----------------------------------------------------- onboarding
            Rectangle {
                width: parent.width
                height: 216
                radius: Theme.radius.lg
                color: Theme.color.surface
                border.width: 1
                border.color: Theme.color.borderSubtle
                visible: !page.hasRecent

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.space.xxl
                    spacing: Theme.space.md

                    Text {
                        text: Locale.t("home.onboarding.title")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.display
                        font.weight: Theme.type.weightSemibold
                        color: Theme.color.textPrimary
                        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.maximumWidth: 560
                        text: Locale.t("home.onboarding.body")
                        wrapMode: Text.WordWrap
                        lineHeight: Theme.type.lineBody
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.body
                        color: Theme.color.textSecondary
                        horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space.sm

                        VoButton {
                            variant: "primary"
                            text: Locale.t("home.addFirst")
                            onClicked: page.addGameRequested()
                        }

                        VoButton {
                            text: Locale.t("action.scanSteam")
                            onClicked: page.scanRequested()
                        }

                        Item { Layout.fillWidth: true }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // ---------------------------------------------------------- stats
            Rectangle {
                width: parent.width
                height: 96
                radius: Theme.radius.md
                color: Theme.color.surface
                border.width: 1
                border.color: Theme.color.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.space.xl
                    spacing: Theme.space.xl

                    VoStat {
                        Layout.fillWidth: true
                        label: Locale.t("home.stat.games")
                        value: Locale.num(page.totalGames)
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.color.borderSubtle
                    }

                    VoStat {
                        Layout.fillWidth: true
                        label: Locale.t("home.stat.favorites")
                        value: Locale.num(page.favoriteGames)
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.color.borderSubtle
                    }

                    VoStat {
                        Layout.fillWidth: true
                        label: Locale.t("home.stat.lastBackup")
                        value: page.lastBackupLabel !== ""
                               ? page.lastBackupLabel
                               : (page.backupConfigured ? Locale.t("home.noBackupYet")
                                                        : Locale.t("common.notConfigured"))
                    }
                }
            }

            // --------------------------------------------------------- recent
            Column {
                width: parent.width
                spacing: Theme.space.md

                Text {
                    width: parent.width
                    text: Locale.t("home.recent")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.subtitle
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                Text {
                    width: parent.width
                    visible: !page.hasRecent
                    text: Locale.t("home.recentEmpty")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                Row {
                    spacing: Theme.space.md
                    visible: page.hasRecent

                    Repeater {
                        model: page.recentGames

                        delegate: VoGameTile {
                            gameId: modelData.id
                            gameName: modelData.name
                            exePath: modelData.exePath
                            iconPath: modelData.iconPath
                            platform: modelData.platform
                            favorite: modelData.favorite
                            hidden: modelData.hidden
                            playCount: modelData.playCount
                            lastPlayed: modelData.lastPlayed

                            onLaunchRequested: page.launchRequested(exePath, gameName)
                            onDetailsRequested: page.detailsRequested(gameId)
                            onFavoriteToggled: page.favoriteToggled(gameId, !favorite)
                            onHideRequested: page.hideRequested(gameId, gameName)
                            onUnhideRequested: page.unhideRequested(gameId)
                            onRemoveRequested: page.removeRequested(gameId, gameName)
                            onOpenFolderRequested: page.openFolderRequested(exePath)
                        }
                    }
                }
            }

            // ------------------------------------------------------- protection
            Rectangle {
                width: parent.width
                height: 96
                radius: Theme.radius.md
                color: Theme.color.surface
                border.width: 1
                border.color: Theme.color.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.space.xl
                    spacing: Theme.space.md

                    VoIcon {
                        name: "shield"
                        iconSize: Theme.size.iconLg
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: Theme.space.xxs

                        Text {
                            text: Locale.t("home.protection")
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.subtitle
                            font.weight: Theme.type.weightSemibold
                            color: Theme.color.textPrimary
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }

                        Text {
                            text: page.backupConfigured
                                  ? (page.lastBackupLabel !== ""
                                     ? Locale.t("saves.lastBackup") + " · " + page.lastBackupLabel
                                     : Locale.t("home.protectionEmpty"))
                                  : Locale.t("common.notConfigured")
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textSecondary
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }
                    }

                    VoButton {
                        text: Locale.t("home.openSaves")
                        onClicked: page.openSavesRequested()
                    }
                }
            }
        }
    }
}
