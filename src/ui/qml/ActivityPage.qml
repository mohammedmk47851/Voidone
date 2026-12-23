import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Activity is the launch history the database actually records: games with a
  last-played timestamp, grouped by recency. No synthetic events.
*/
Item {
    id: page

    property var items: []

    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null

    signal launchRequested(string exePath, string name)
    signal detailsRequested(int id)
    signal favoriteToggled(int id, bool favorite)
    signal hideRequested(int id, string name)
    signal unhideRequested(int id)
    signal removeRequested(int id, string name)
    signal openFolderRequested(string path)

    function refresh() {
        if (!hasModel) {
            items = []
            return
        }

        var games = gameModel.recentGames(200)
        var groups = [
            { "key": "today", "label": VoLocale.t("time.today") },
            { "key": "thisWeek", "label": VoLocale.t("time.thisWeek") },
            { "key": "earlier", "label": VoLocale.t("time.earlier") }
        ]

        var result = []
        for (var g = 0; g < groups.length; ++g) {
            var group = groups[g]
            var members = []
            for (var i = 0; i < games.length; ++i) {
                if (VoUtil.groupFor(games[i].lastPlayed) === group.key)
                    members.push(games[i])
            }
            if (members.length === 0)
                continue
            result.push({ "kind": "header", "title": group.label })
            for (var j = 0; j < members.length; ++j)
                result.push({ "kind": "game", "game": members[j] })
        }
        items = result
    }

    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

    Connections {
        target: page.hasModel ? gameModel : null
        function onRevisionChanged() { page.refresh() }
    }

    Connections {
        target: VoLocale
        function onLanguageChanged() { page.refresh() }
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
            y: Theme.space.xl
            width: Math.min(flick.width - Theme.space.xxl * 2, 1040)
            spacing: Theme.space.md

            Column {
                width: parent.width
                spacing: Theme.space.xs

                Text {
                    width: parent.width
                    text: VoLocale.t("activity.title")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.display
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("activity.subtitle")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            Item {
                width: parent.width
                height: page.items.length === 0 ? 320 : 0
                visible: page.items.length === 0

                VoEmptyState {
                    anchors.centerIn: parent
                    iconName: "activity"
                    title: VoLocale.t("activity.empty.title")
                    body: VoLocale.t("activity.empty.body")
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: page.items

                    delegate: Item {
                        id: entryItem

                        readonly property var entry: modelData
                        readonly property var game: entry && entry.game ? entry.game : ({})
                        readonly property bool isHeader: entry && entry.kind === "header"

                        width: content.width
                        height: isHeader ? 44 : 64

                        Text {
                            visible: entryItem.isHeader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.space.xs
                            text: entryItem.isHeader ? entry.title : ""
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            font.weight: Theme.type.weightSemibold
                            color: Theme.color.textTertiary
                            horizontalAlignment: Text.AlignLeft
                        }

                        VoGameRow {
                            id: activityRow
                            visible: !entryItem.isHeader
                            width: parent.width
                            height: 64

                            gameId: entryItem.game.id !== undefined ? entryItem.game.id : -1
                            gameName: entryItem.game.name !== undefined ? entryItem.game.name : ""
                            exePath: entryItem.game.exePath !== undefined ? entryItem.game.exePath : ""
                            iconPath: entryItem.game.iconPath !== undefined ? entryItem.game.iconPath : ""
                            platform: entryItem.game.platform !== undefined ? entryItem.game.platform : ""
                            favorite: entryItem.game.favorite === true
                            hidden: entryItem.game.hidden === true
                            playCount: entryItem.game.playCount !== undefined ? entryItem.game.playCount : 0
                            lastPlayed: entryItem.game.lastPlayed !== undefined ? entryItem.game.lastPlayed : 0

                            onSelected: activityRow.forceActiveFocus()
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
        }
    }
}
