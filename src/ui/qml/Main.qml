import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtCore

/*
  Quiet Console shell: a calm rail, one command bar, and a single stack of
  pages. Every action that changes library state is centralised here so the
  same confirmation and the same undo path apply everywhere.
*/
ApplicationWindow {
    id: root

    visible: true
    title: "VoidOne"
    color: Theme.color.bg
    minimumWidth: 1040
    minimumHeight: 700

    property string currentPage: "home"
    property bool railCompact: windowStore.railCompact
    property string libraryView: windowStore.libraryView
    property bool scanning: false
    property var pendingRemove: null
    readonly property bool modalOpen: addGameDialog.opened || gameDetails.opened
                                      || removeDialog.opened || savesPage.dialogOpen

    readonly property var pageOrder: ["home", "library", "saves", "activity", "settings"]
    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null
    readonly property bool hasScanner: typeof steamScanner !== "undefined" && steamScanner !== null
    readonly property int pageIndex: Math.max(0, pageOrder.indexOf(currentPage))
    readonly property string pageLabel: pageLabelFor(currentPage)

    function pageLabelFor(page) {
        if (page === "library")
            return VoLocale.t("nav.library")
        if (page === "saves")
            return VoLocale.t("nav.saves")
        if (page === "activity")
            return VoLocale.t("nav.activity")
        if (page === "settings")
            return VoLocale.t("nav.settings")
        return VoLocale.t("nav.home")
    }

    function goSearch() {
        currentPage = "library"
        Qt.callLater(function () { libraryPage.focusSearch() })
    }

    function gameNameForPath(path) {
        if (!hasModel || !path || path === "")
            return ""
        var game = gameModel.findGameByPath(path)
        if (game && game.name !== undefined)
            return String(game.name)
        return VoUtil.baseName(path)
    }

    function launchGame(exePath, name) {
        if (!hasModel)
            return
        if (!exePath || exePath === "") {
            toastHost.show(VoLocale.t("toast.launchFailedEmpty"), "error")
            return
        }
        var display = (name && name !== "") ? name : VoUtil.baseName(exePath)
        if (gameModel.launchGame(exePath))
            toastHost.show(VoLocale.t("toast.launched", display), "success")
    }

    function handleLaunchFailure(reason, detail) {
        var name = gameNameForPath(detail)
        var message = ""
        if (reason === 1)
            message = VoLocale.t("toast.launchFailedEmpty")
        else if (reason === 2)
            message = VoLocale.t("toast.launchFailedMissing", name)
        else if (reason === 3)
            message = VoLocale.t("toast.launchFailedNotExecutable", name)
        else if (reason === 4)
            message = VoLocale.t("toast.launchFailedStart", name)
        else
            message = VoLocale.t("toast.launchFailed",
                               name !== "" ? name : VoUtil.baseName(detail))
        toastHost.show(message, "error")
    }

    function setFavorite(id, favorite) {
        if (hasModel && id >= 0)
            gameModel.setFavorite(id, favorite)
    }

    function hideGame(id, name) {
        if (!hasModel || id < 0)
            return
        gameModel.hideGame(id, true)
        toastHost.show(VoLocale.t("notify.hiddenUndo"), "info",
                       VoLocale.t("toast.undo"), function () {
            if (root.hasModel)
                gameModel.hideGame(id, false)
        })
    }

    function unhideGame(id) {
        if (!hasModel || id < 0)
            return
        var game = gameModel.getGameDetails(id)
        gameModel.hideGame(id, false)
        if (game && game.name !== undefined)
            toastHost.show(VoLocale.t("toast.unhidden", String(game.name)), "success")
    }

    function askRemove(id, name) {
        if (!hasModel || id < 0)
            return
        pendingRemove = { "id": id, "name": name }
        removeDialog.open()
    }

    function performRemove() {
        if (!pendingRemove || !hasModel) {
            pendingRemove = null
            return
        }
        var entry = pendingRemove
        pendingRemove = null
        if (gameModel.removeGame(entry.id))
            toastHost.show(VoLocale.t("details.removedToast", entry.name), "success")
        else
            toastHost.show(VoLocale.t("toast.error"), "error")
    }

    function openGameFolder(path) {
        if (!VoUtil.openFolder(VoUtil.dirName(path)))
            toastHost.show(VoLocale.t("details.openFolderFailed"), "error")
    }

    function startSteamScan() {
        if (scanning || !hasScanner)
            return
        scanning = true
        scanWatchdog.restart()
        steamScanner.startAsyncScan()
        toastHost.show(VoLocale.t("library.scanning"), "info")
    }

    // --------------------------------------------------------------- window --
    palette {
        window: Theme.color.bg
        windowText: Theme.color.textPrimary
        base: Theme.color.inset
        text: Theme.color.textPrimary
        button: Theme.color.raised
        buttonText: Theme.color.textPrimary
        highlight: Theme.color.accent
        highlightedText: Theme.color.textOnAccent
        mid: Theme.color.borderStrong
        dark: Theme.color.inset
        light: Theme.color.borderSubtle
        toolTipBase: Theme.color.raised
        toolTipText: Theme.color.textPrimary
    }

    background: Rectangle {
        color: Theme.color.bg
    }

    Settings {
        id: windowStore
        category: "window"
        property int x: -1
        property int y: -1
        property int width: 1280
        property int height: 820
        property bool railCompact: false
        property string libraryView: "grid"
    }

    onRailCompactChanged: windowStore.railCompact = railCompact
    onLibraryViewChanged: windowStore.libraryView = libraryView

    Component.onCompleted: {
        var availableWidth = Screen.desktopAvailableWidth
        var availableHeight = Screen.desktopAvailableHeight
        width = Math.min(Math.max(minimumWidth, windowStore.width),
                         Math.max(minimumWidth, availableWidth - 32))
        height = Math.min(Math.max(minimumHeight, windowStore.height),
                          Math.max(minimumHeight, availableHeight - 32))

        var minVisible = 120
        var savedX = windowStore.x
        var savedY = windowStore.y
        var visibleX = savedX > Screen.virtualX - width + minVisible
                       && savedX < Screen.virtualX + availableWidth - minVisible
        var visibleY = savedY > Screen.virtualY - 40
                       && savedY < Screen.virtualY + availableHeight - minVisible
        // -1 is the "never saved" sentinel; negative coordinates are valid on
        // monitors left of or above the primary display.
        if (savedX !== -1 && savedY !== -1 && visibleX && visibleY) {
            x = savedX
            y = savedY
        } else {
            x = Screen.virtualX + Math.round((availableWidth - width) / 2)
            y = Screen.virtualY + Math.round((availableHeight - height) / 2)
        }
        // Start with no arbitrary control focused; Tab enters the focus chain.
        contentItem.forceActiveFocus()
    }

    onClosing: {
        if (visibility === Window.Windowed) {
            windowStore.x = x
            windowStore.y = y
            windowStore.width = width
            windowStore.height = height
        }
        windowStore.railCompact = railCompact
        windowStore.libraryView = libraryView
    }

    // ------------------------------------------------------------ shortcuts --
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: !root.modalOpen
        onActivated: root.goSearch()
    }

    Shortcut {
        sequences: [StandardKey.New]
        enabled: !root.modalOpen
        onActivated: addGameDialog.open()
    }

    Shortcut { sequence: "Ctrl+1"; enabled: !root.modalOpen; onActivated: root.currentPage = "home" }
    Shortcut { sequence: "Ctrl+2"; enabled: !root.modalOpen; onActivated: root.currentPage = "library" }
    Shortcut { sequence: "Ctrl+3"; enabled: !root.modalOpen; onActivated: root.currentPage = "saves" }
    Shortcut { sequence: "Ctrl+4"; enabled: !root.modalOpen; onActivated: root.currentPage = "activity" }
    Shortcut { sequence: "Ctrl+5"; enabled: !root.modalOpen; onActivated: root.currentPage = "settings" }

    // ---------------------------------------------------------------- shell --
    Item {
        id: shell
        anchors.fill: parent
        LayoutMirroring.enabled: VoLocale.rtl
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ---------------------------------------------------------- rail
            Rectangle {
                id: rail
                Layout.fillHeight: true
                Layout.preferredWidth: root.railCompact ? Theme.size.railCompact
                                                        : Theme.size.rail
                color: Theme.color.surface

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.railCompact ? Theme.space.sm : Theme.space.md
                    spacing: Theme.space.xs

                    RowLayout {
                        Layout.fillWidth: !root.railCompact
                        Layout.preferredHeight: 56
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        spacing: Theme.space.sm

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: Theme.radius.sm
                            color: Theme.color.accentSoft
                            border.width: 1
                            border.color: Theme.color.accent

                            Text {
                                anchors.centerIn: parent
                                text: "V"
                                font.family: Theme.type.family
                                font.pixelSize: Theme.type.title
                                font.weight: Theme.type.weightSemibold
                                color: Theme.color.accent
                            }
                        }

                        Column {
                            visible: !root.railCompact
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                width: parent.width
                                text: "VoidOne"
                                elide: Text.ElideRight
                                font.family: Theme.type.family
                                font.pixelSize: Theme.type.subtitle
                                font.weight: Theme.type.weightSemibold
                                color: Theme.color.textPrimary
                                horizontalAlignment: Text.AlignLeft
                            }

                            Text {
                                width: parent.width
                                text: VoLocale.t("app.tagline")
                                elide: Text.ElideRight
                                font.family: Theme.type.family
                                font.pixelSize: Theme.type.micro
                                color: Theme.color.textTertiary
                                horizontalAlignment: Text.AlignLeft
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        Layout.topMargin: Theme.space.sm
                        Layout.bottomMargin: Theme.space.sm
                        color: Theme.color.borderSubtle
                    }

                    VoNavItem {
                        Layout.fillWidth: !root.railCompact
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        compact: root.railCompact
                        selected: root.currentPage === "home"
                        iconName: "home"
                        label: VoLocale.t("nav.home")
                        onClicked: root.currentPage = "home"
                    }

                    VoNavItem {
                        Layout.fillWidth: !root.railCompact
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        compact: root.railCompact
                        selected: root.currentPage === "library"
                        iconName: "library"
                        label: VoLocale.t("nav.library")
                        onClicked: root.currentPage = "library"
                    }

                    VoNavItem {
                        Layout.fillWidth: !root.railCompact
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        compact: root.railCompact
                        selected: root.currentPage === "saves"
                        iconName: "shield"
                        label: VoLocale.t("nav.saves")
                        onClicked: root.currentPage = "saves"
                    }

                    VoNavItem {
                        Layout.fillWidth: !root.railCompact
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        compact: root.railCompact
                        selected: root.currentPage === "activity"
                        iconName: "activity"
                        label: VoLocale.t("nav.activity")
                        onClicked: root.currentPage = "activity"
                    }

                    VoNavItem {
                        Layout.fillWidth: !root.railCompact
                        Layout.alignment: root.railCompact ? Qt.AlignHCenter : Qt.AlignLeft
                        compact: root.railCompact
                        selected: root.currentPage === "settings"
                        iconName: "settings"
                        label: VoLocale.t("nav.settings")
                        onClicked: root.currentPage = "settings"
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space.xs

                        VoIconButton {
                            boxSize: root.railCompact ? 28 : 32
                            iconSize: 16
                            iconName: "globe"
                            tooltip: VoLocale.t("a11y.language")
                            onClicked: VoLocale.toggleLanguage()
                        }

                        Text {
                            visible: !root.railCompact
                            Layout.fillWidth: true
                            text: VoLocale.isPersian ? "فارسی" : "English"
                            elide: Text.ElideRight
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textSecondary
                            horizontalAlignment: Text.AlignLeft
                        }

                        VoIconButton {
                            boxSize: root.railCompact ? 28 : 32
                            iconSize: 16
                            iconName: "panel"
                            tooltip: root.railCompact ? VoLocale.t("a11y.expandRail")
                                                      : VoLocale.t("a11y.collapseRail")
                            onClicked: root.railCompact = !root.railCompact
                        }
                    }
                }
            }

            // ------------------------------------------------------- content
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.size.topBar
                    color: Theme.color.bg

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.space.xxl
                        anchors.rightMargin: Theme.space.xxl
                        spacing: Theme.space.sm

                        Rectangle {
                            Layout.preferredWidth: 4
                            Layout.preferredHeight: 16
                            radius: 2
                            Layout.alignment: Qt.AlignVCenter
                            color: Theme.color.accent
                        }

                        Text {
                            text: VoLocale.isPersian ? root.pageLabel
                                                   : root.pageLabel.toUpperCase()
                            elide: Text.ElideRight
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.micro
                            font.weight: Theme.type.weightSemibold
                            font.letterSpacing: VoLocale.isPersian ? 0 : 1.2
                            color: Theme.color.textTertiary
                            horizontalAlignment: Text.AlignLeft
                        }

                        Item { Layout.fillWidth: true }

                        VoIconButton {
                            iconName: "search"
                            tooltip: VoLocale.t("a11y.search")
                            onClicked: root.goSearch()
                        }

                        VoButton {
                            text: root.scanning ? VoLocale.t("action.scanning")
                                                : VoLocale.t("action.scanSteam")
                            enabled: !root.scanning
                            onClicked: root.startSteamScan()
                        }

                        VoButton {
                            variant: "primary"
                            iconName: "add-dark"
                            text: VoLocale.t("action.addGame")
                            onClicked: addGameDialog.open()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.color.borderSubtle
                }

                StackLayout {
                    id: pages
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: root.pageIndex

                    HomePage {
                        id: homePage
                        onAddGameRequested: addGameDialog.open()
                        onScanRequested: root.startSteamScan()
                        onOpenLibraryRequested: root.currentPage = "library"
                        onOpenSavesRequested: root.currentPage = "saves"
                        onLaunchRequested: function (exePath, name) { root.launchGame(exePath, name) }
                        onDetailsRequested: function (id) { gameDetails.openFor(id) }
                        onFavoriteToggled: function (id, favorite) { root.setFavorite(id, favorite) }
                        onHideRequested: function (id, name) { root.hideGame(id, name) }
                        onUnhideRequested: function (id) { root.unhideGame(id) }
                        onRemoveRequested: function (id, name) { root.askRemove(id, name) }
                        onOpenFolderRequested: function (path) { root.openGameFolder(path) }
                    }

                    LibraryPage {
                        id: libraryPage
                        viewMode: root.libraryView
                        onViewModeChanged: root.libraryView = viewMode
                        onAddGameRequested: addGameDialog.open()
                        onScanRequested: root.startSteamScan()
                        onLaunchRequested: function (exePath, name) { root.launchGame(exePath, name) }
                        onDetailsRequested: function (id) { gameDetails.openFor(id) }
                        onFavoriteToggled: function (id, favorite) { root.setFavorite(id, favorite) }
                        onHideRequested: function (id, name) { root.hideGame(id, name) }
                        onUnhideRequested: function (id) { root.unhideGame(id) }
                        onRemoveRequested: function (id, name) { root.askRemove(id, name) }
                        onOpenFolderRequested: function (path) { root.openGameFolder(path) }
                    }

                    SavesPage {
                        id: savesPage
                        onNotify: function (message, kind) { toastHost.show(message, kind) }
                    }

                    ActivityPage {
                        id: activityPage
                        onLaunchRequested: function (exePath, name) { root.launchGame(exePath, name) }
                        onDetailsRequested: function (id) { gameDetails.openFor(id) }
                        onFavoriteToggled: function (id, favorite) { root.setFavorite(id, favorite) }
                        onHideRequested: function (id, name) { root.hideGame(id, name) }
                        onUnhideRequested: function (id) { root.unhideGame(id) }
                        onRemoveRequested: function (id, name) { root.askRemove(id, name) }
                        onOpenFolderRequested: function (path) { root.openGameFolder(path) }
                    }

                    SettingsPage {
                        id: settingsPage
                        onOpenSavesRequested: root.currentPage = "saves"
                        onNotify: function (message, kind) { toastHost.show(message, kind) }
                    }
                }
            }
        }

    }

    // Toasts live in the overlaid layer above modal dialogs, so feedback from
    // actions inside a dialog is never hidden behind the scrim.
    VoToastHost {
        id: toastHost
        parent: Overlay.overlay
        anchors.fill: parent
        anchors.margins: Theme.space.lg
        z: 10000
    }

    // -------------------------------------------------------------- dialogs --
    AddGameDialog {
        id: addGameDialog
        onNotify: function (message, kind) { toastHost.show(message, kind) }
    }

    GameDetailsDialog {
        id: gameDetails
        onNotify: function (message, kind) { toastHost.show(message, kind) }
        onLaunchRequested: function (exePath, name) { root.launchGame(exePath, name) }
        onFavoriteToggled: function (id, favorite) { root.setFavorite(id, favorite) }
        onHideRequested: function (id, name) { root.hideGame(id, name) }
        onUnhideRequested: function (id) { root.unhideGame(id) }
        onRemoveRequested: function (id, name) { root.askRemove(id, name) }
        onOpenFolderRequested: function (path) { root.openGameFolder(path) }
    }

    VoConfirmDialog {
        id: removeDialog
        title: VoLocale.t("details.removeTitle")
        message: root.pendingRemove !== null
                 ? VoLocale.t("details.removeBody", root.pendingRemove.name)
                 : ""
        confirmText: VoLocale.t("details.removeConfirm")
        destructive: true
        onConfirmed: {
            removeDialog.close()
            root.performRemove()
        }
    }

    // ------------------------------------------------------------- plumbing --
    Connections {
        target: root.hasModel ? gameModel : null
        function onLaunchFailed(reason, detail) {
            root.handleLaunchFailure(reason, detail)
        }
    }

    Connections {
        target: root.hasScanner ? steamScanner : null

        function onScanCompleted(count) {
            root.scanning = false
            scanWatchdog.stop()
            if (root.hasModel)
                gameModel.loadGamesFromDatabase()
            toastHost.show(VoLocale.t("library.scanDone", VoLocale.num(count)), "success")
        }

        function onScanFailed(message) {
            root.scanning = false
            scanWatchdog.stop()
            // Keep backend detail in the log; the UI stays localized.
            console.warn("Steam scan failed:", message)
            toastHost.show(VoLocale.t("errors.scanFailed"), "error")
        }
    }

    // Safety net: a scanner that never reports back must not leave the UI stuck.
    Timer {
        id: scanWatchdog
        interval: 120000
        repeat: false
        onTriggered: {
            root.scanning = false
            toastHost.show(VoLocale.t("library.scanTimeout"), "error")
        }
    }
}
