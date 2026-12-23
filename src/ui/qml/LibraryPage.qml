import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Library: search, filter, sort, and one consistent game delegate in grid or
  list form. All state lives in GameModel; this page never keeps a second copy.
*/
Item {
    id: page

    property string viewMode: "grid"

    signal addGameRequested()
    signal scanRequested()
    signal launchRequested(string exePath, string name)
    signal detailsRequested(int id)
    signal favoriteToggled(int id, bool favorite)
    signal hideRequested(int id, string name)
    signal unhideRequested(int id)
    signal removeRequested(int id, string name)
    signal openFolderRequested(string path)

    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null
    readonly property int shownCount: hasModel ? gameModel.count : 0
    readonly property int totalCount: hasModel ? gameModel.totalCount : 0
    readonly property int hiddenCount: hasModel ? gameModel.hiddenCount : 0
    readonly property string filterMode: hasModel ? gameModel.filterMode : "all"
    readonly property bool hiddenView: filterMode === "hidden"
    readonly property bool filtering: hasModel && (gameModel.searchText !== "" || filterMode !== "all")
    readonly property bool noGamesAtAll: totalCount === 0 && hiddenCount === 0

    readonly property string emptyIcon: noGamesAtAll ? "library"
                                                   : (hiddenView ? "shield" : "search")
    readonly property string emptyTitle: noGamesAtAll
                                         ? VoLocale.t("library.empty.title")
                                         : (hiddenView ? VoLocale.t("library.noHidden.title")
                                                       : VoLocale.t("library.noResults.title"))
    readonly property string emptyBody: noGamesAtAll
                                        ? VoLocale.t("library.empty.body")
                                        : (hiddenView ? VoLocale.t("library.noHidden.body")
                                                      : VoLocale.t("library.noResults.body"))

    function focusSearch() {
        searchField.forceFocus()
    }

    function clearFilters() {
        searchField.text = ""
        if (hasModel) {
            gameModel.searchText = ""
            gameModel.filterMode = "all"
        }
    }

    function setFilter(mode) {
        if (hasModel)
            gameModel.filterMode = mode
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space.xxl
        anchors.rightMargin: Theme.space.xxl
        anchors.topMargin: Theme.space.xl
        anchors.bottomMargin: Theme.space.lg
        spacing: Theme.space.lg

        // ------------------------------------------------------------ header
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.md

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.space.xs

                Text {
                    Layout.fillWidth: true
                    text: VoLocale.t("library.title")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.display
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }

                Text {
                    Layout.fillWidth: true
                    text: VoLocale.t("library.subtitle")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            VoBadge {
                visible: page.totalCount > 0
                text: VoLocale.t("library.count", VoLocale.num(page.totalCount))
                tone: "neutral"
            }
        }

        // ----------------------------------------------------------- toolbar
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            VoIcon {
                name: "search"
                iconSize: Theme.size.iconSm
                opacity: 0.7
            }

            VoTextField {
                id: searchField
                Layout.fillWidth: true
                Layout.minimumWidth: 180
                placeholder: VoLocale.t("library.searchPlaceholder")
                text: page.hasModel ? gameModel.searchText : ""
                onEdited: {
                    if (page.hasModel)
                        gameModel.searchText = text
                }
                onEscapePressed: {
                    page.clearFilters()
                    searchField.forceFocus()
                }
            }

            VoButton {
                id: sortButton

                readonly property string sortLabel: {
                    var mode = page.hasModel ? gameModel.sortMode : "name"
                    if (mode === "recent")
                        return VoLocale.t("library.sort.recent")
                    if (mode === "added")
                        return VoLocale.t("library.sort.added")
                    return VoLocale.t("library.sort.name")
                }

                text: sortLabel
                iconName: "sort"
                onClicked: sortMenu.open()

                VoMenu {
                    id: sortMenu
                    width: 190
                    y: sortButton.height + 4
                    x: VoLocale.rtl ? sortButton.width - width : 0

                    VoMenuItem {
                        text: VoLocale.t("library.sort.name")
                        onTriggered: {
                            if (page.hasModel)
                                gameModel.sortMode = "name"
                        }
                    }
                    VoMenuItem {
                        text: VoLocale.t("library.sort.recent")
                        onTriggered: {
                            if (page.hasModel)
                                gameModel.sortMode = "recent"
                        }
                    }
                    VoMenuItem {
                        text: VoLocale.t("library.sort.added")
                        onTriggered: {
                            if (page.hasModel)
                                gameModel.sortMode = "added"
                        }
                    }
                }
            }

            VoIconButton {
                toggle: true
                selected: page.viewMode === "grid"
                iconName: "grid"
                tooltip: VoLocale.t("library.view.grid")
                onClicked: page.viewMode = "grid"
            }

            VoIconButton {
                toggle: true
                selected: page.viewMode === "list"
                iconName: "list"
                tooltip: VoLocale.t("library.view.list")
                onClicked: page.viewMode = "list"
            }
        }

        // ----------------------------------------------------------- filters
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            VoChip {
                text: VoLocale.t("library.filter.all")
                selected: page.filterMode === "all"
                onClicked: page.setFilter("all")
            }

            VoChip {
                text: VoLocale.t("library.filter.favorites")
                selected: page.filterMode === "favorites"
                onClicked: page.setFilter("favorites")
            }

            VoChip {
                text: VoLocale.t("library.filter.steam")
                selected: page.filterMode === "steam"
                onClicked: page.setFilter("steam")
            }

            VoChip {
                text: VoLocale.t("library.filter.custom")
                selected: page.filterMode === "custom"
                onClicked: page.setFilter("custom")
            }

            VoChip {
                text: VoLocale.t("library.filter.hidden")
                selected: page.hiddenView
                onClicked: page.setFilter("hidden")
            }

            Item { Layout.fillWidth: true }

            Text {
                text: page.filtering
                      ? VoLocale.t("library.results", VoLocale.num(page.shownCount))
                      : VoLocale.t("library.count", VoLocale.num(page.shownCount))
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textTertiary
                horizontalAlignment: Text.AlignLeft
            }
        }

        // ------------------------------------------------------ hidden notice
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            visible: page.hiddenView
            radius: Theme.radius.sm
            color: Theme.color.warningSoft
            border.width: 1
            border.color: Theme.color.warning

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.space.md
                anchors.rightMargin: Theme.space.md
                spacing: Theme.space.sm

                VoIcon {
                    name: "alert"
                    iconSize: Theme.size.iconSm
                }

                Text {
                    Layout.fillWidth: true
                    text: VoLocale.t("library.hiddenNotice")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textPrimary
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }

        // ----------------------------------------------------------- content
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                id: viewLoader
                anchors.fill: parent
                visible: page.shownCount > 0
                sourceComponent: page.viewMode === "grid" ? gridComponent : listComponent
            }

            VoEmptyState {
                anchors.centerIn: parent
                visible: page.shownCount === 0
                iconName: page.emptyIcon
                title: page.emptyTitle
                body: page.emptyBody

                VoButton {
                    visible: page.noGamesAtAll
                    variant: "primary"
                    iconName: "add-dark"
                    text: VoLocale.t("action.addGame")
                    onClicked: page.addGameRequested()
                }

                VoButton {
                    visible: page.noGamesAtAll
                    text: VoLocale.t("action.scanSteam")
                    onClicked: page.scanRequested()
                }

                VoButton {
                    visible: !page.noGamesAtAll && !page.hiddenView && !page.filtering
                    text: VoLocale.t("library.showHidden")
                    onClicked: page.setFilter("hidden")
                }

                VoButton {
                    visible: !page.noGamesAtAll && (page.hiddenView || page.filtering)
                    text: VoLocale.t("library.clearFilters")
                    onClicked: page.clearFilters()
                }
            }
        }
    }

    Component {
        id: gridComponent

        GridView {
            id: gridView
            anchors.fill: parent
            clip: true
            focus: true
            activeFocusOnTab: true
            cellWidth: 196
            cellHeight: 312
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: VoScrollBar {}
            model: page.hasModel ? gameModel : null

            onCountChanged: {
                if (currentIndex >= count)
                    currentIndex = Math.max(0, count - 1)
            }

            delegate: VoGameTile {
                width: 180
                height: 300
                current: GridView.isCurrentItem

                gameId: model.id
                gameName: model.name
                exePath: model.exePath
                iconPath: model.iconPath
                platform: model.platform
                favorite: model.favorite
                hidden: model.hidden
                playCount: model.playCount
                lastPlayed: model.lastPlayed

                onSelected: {
                    gridView.currentIndex = index
                    gridView.forceActiveFocus()
                }
                onLaunchRequested: page.launchRequested(exePath, gameName)
                onDetailsRequested: page.detailsRequested(gameId)
                onFavoriteToggled: page.favoriteToggled(gameId, !favorite)
                onHideRequested: page.hideRequested(gameId, gameName)
                onUnhideRequested: page.unhideRequested(gameId)
                onRemoveRequested: page.removeRequested(gameId, gameName)
                onOpenFolderRequested: page.openFolderRequested(exePath)
            }

            Keys.onPressed: function (event) {
                var item = gridView.itemAtIndex(gridView.currentIndex)
                if (!item)
                    return
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    page.launchRequested(item.exePath, item.gameName)
                    event.accepted = true
                } else if (event.key === Qt.Key_Space) {
                    page.detailsRequested(item.gameId)
                    event.accepted = true
                } else if (event.key === Qt.Key_F) {
                    page.favoriteToggled(item.gameId, !item.favorite)
                    event.accepted = true
                }
            }
        }
    }

    Component {
        id: listComponent

        ListView {
            id: listView
            anchors.fill: parent
            clip: true
            focus: true
            activeFocusOnTab: true
            spacing: Theme.space.xxs
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: VoScrollBar {}
            model: page.hasModel ? gameModel : null

            onCountChanged: {
                if (currentIndex >= count)
                    currentIndex = Math.max(0, count - 1)
            }

            delegate: VoGameRow {
                width: listView.width
                height: 64
                current: ListView.isCurrentItem

                gameId: model.id
                gameName: model.name
                exePath: model.exePath
                iconPath: model.iconPath
                platform: model.platform
                favorite: model.favorite
                hidden: model.hidden
                playCount: model.playCount
                lastPlayed: model.lastPlayed

                onSelected: {
                    listView.currentIndex = index
                    listView.forceActiveFocus()
                }
                onLaunchRequested: page.launchRequested(exePath, gameName)
                onDetailsRequested: page.detailsRequested(gameId)
                onFavoriteToggled: page.favoriteToggled(gameId, !favorite)
                onHideRequested: page.hideRequested(gameId, gameName)
                onUnhideRequested: page.unhideRequested(gameId)
                onRemoveRequested: page.removeRequested(gameId, gameName)
                onOpenFolderRequested: page.openFolderRequested(exePath)
            }

            Keys.onPressed: function (event) {
                var item = listView.itemAtIndex(listView.currentIndex)
                if (!item)
                    return
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    page.launchRequested(item.exePath, item.gameName)
                    event.accepted = true
                } else if (event.key === Qt.Key_Space) {
                    page.detailsRequested(item.gameId)
                    event.accepted = true
                } else if (event.key === Qt.Key_F) {
                    page.favoriteToggled(item.gameId, !item.favorite)
                    event.accepted = true
                }
            }
        }
    }
}
