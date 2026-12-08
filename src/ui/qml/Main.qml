/****************************************************************************
**  V O I D O N E   -   Free & Source-Available PC Gaming Platform
**  Platform Shell v2
**  Copyright (C) 2026 VoidOne
****************************************************************************/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// ApplicationWindow (not a bare Window): popups, dialogs and tooltips need its
// overlay layer and palette to render and theme correctly.
ApplicationWindow {
    id: root

    width: Math.round(Screen.desktopAvailableWidth * 0.86)
    height: Math.round(Screen.desktopAvailableHeight * 0.86)
    minimumWidth: 1040
    minimumHeight: 700
    visible: true
    title: qsTr("VoidOne")
    color: theme.background

    property string currentPage: "home"
    property bool sidebarCompact: false
    property bool scanning: false
    property bool toastError: false

    readonly property var pageOrder: ["home", "library", "activity", "settings"]
    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null
    readonly property int gameCount: hasModel ? gameModel.count : 0

    QtObject {
        id: theme
        readonly property color background: "#070a0f"
        readonly property color surface3: "#152331"
        readonly property color cyan: "#00e5ff"
        readonly property color cyanSoft: "#00e5ff18"
        readonly property color cyanLine: "#00e5ff42"
        readonly property color text: "#eef5fa"
        readonly property color muted: "#74889c"
        readonly property color dim: "#415365"
        readonly property color success: "#38d996"
        readonly property color danger: "#ff5f70"
    }

    // Unstyled controls (SpinBox, TabButton, scroll bars, tooltips...) inherit this.
    palette {
        window: "#070a0f"
        windowText: "#eef5fa"
        base: "#0b1118"
        text: "#eef5fa"
        button: "#101a24"
        buttonText: "#eef5fa"
        highlight: "#00e5ff"
        highlightedText: "#041015"
        mid: "#1b2735"
        dark: "#0a0f16"
        light: "#26394a"
        toolTipBase: "#101a24"
        toolTipText: "#eef5fa"
    }

    background: Rectangle {
        color: theme.background

        // Ambient platform lighting
        Rectangle {
            width: 520; height: 520; radius: 260
            x: parent.width - 310
            y: -290
            color: "#00e5ff08"
        }
        Rectangle {
            width: 420; height: 420; radius: 210
            x: -250
            y: parent.height - 120
            color: "#2478ff06"
        }
    }

    // ------------------------------------------------------------ helpers --

    function showNotification(message, isError) {
        toastError = isError === true
        toast.text = message
        toastAnimation.restart()
    }

    function launchGame(path) {
        if (!hasModel || !path || path.length === 0)
            return
        var ok = gameModel.launchGame(path)
        if (ok === false)
            showNotification(qsTr("Could not launch this game."), true)
        else
            showNotification(qsTr("Launching game..."), false)
    }

    function startSteamScan() {
        if (scanning)
            return
        scanning = true
        scanWatchdog.restart()
        steamScanner.startAsyncScan()
        showNotification(qsTr("Scanning installed Steam games..."), false)
    }

    Shortcut {
        sequence: StandardKey.Find
        onActivated: searchInput.forceActiveFocus()
    }

    Shortcut {
        sequence: StandardKey.New
        onActivated: addGameDialog.open()
    }

    // Safety net: never leave the Scan button disabled forever.
    Timer {
        id: scanWatchdog
        interval: 120000
        onTriggered: root.scanning = false
    }

    Component.onCompleted: {
        x = Screen.virtualX + Math.round((Screen.desktopAvailableWidth - width) / 2)
        y = Screen.virtualY + Math.round((Screen.desktopAvailableHeight - height) / 2)
        showNotification(qsTr("VoidOne is ready."), false)
    }

    // -------------------------------------------------------------- layout --

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            id: sidebar
            Layout.fillHeight: true
            Layout.preferredWidth: root.sidebarCompact ? 78 : 218
            compact: root.sidebarCompact
            currentPage: root.currentPage
            onPageChanged: function(page) { root.currentPage = page }
        }

        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: "#182635"
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // ---------------------------------------------- command bar --
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                color: "#080c12cc"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 24
                    anchors.rightMargin: 22
                    spacing: 14

                    ToolButton {
                        id: collapseButton
                        text: root.sidebarCompact ? "»" : "«"
                        onClicked: root.sidebarCompact = !root.sidebarCompact
                        ToolTip.visible: hovered
                        ToolTip.delay: 500
                        ToolTip.text: root.sidebarCompact ? qsTr("Expand sidebar") : qsTr("Collapse sidebar")
                        background: Rectangle {
                            radius: 9
                            color: collapseButton.hovered ? "#13202c" : "transparent"
                        }
                        contentItem: Text {
                            text: collapseButton.text
                            color: theme.muted
                            font.pixelSize: 17
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 320
                        Layout.preferredHeight: 38
                        radius: 10
                        color: "#0b1118"
                        border.color: searchInput.activeFocus ? theme.cyanLine : "#172533"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 11
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: "⌕"
                                color: theme.dim
                                font.pixelSize: 19
                            }

                            TextField {
                                id: searchInput
                                Layout.fillWidth: true
                                placeholderText: qsTr("Search your games...  (Ctrl+F)")
                                color: theme.text
                                placeholderTextColor: theme.dim
                                selectionColor: "#00e5ff55"
                                background: Item {}
                                font.pixelSize: 12
                                selectByMouse: true
                                onTextChanged: {
                                    if (root.hasModel)
                                        gameModel.filter(text)
                                    if (text.length > 0 && root.currentPage === "home")
                                        root.currentPage = "library"
                                }
                                Keys.onEscapePressed: text = ""
                            }

                            ToolButton {
                                id: clearButton
                                visible: searchInput.text.length > 0
                                implicitWidth: 24
                                implicitHeight: 24
                                onClicked: searchInput.text = ""
                                background: Rectangle {
                                    radius: 12
                                    color: clearButton.hovered ? "#16222e" : "transparent"
                                }
                                contentItem: Text {
                                    text: "×"
                                    color: theme.muted
                                    font.pixelSize: 16
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: 100
                        radius: 10
                        color: "#0c141c"
                        border.color: "#172533"

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 7
                            Rectangle {
                                Layout.preferredWidth: 7
                                Layout.preferredHeight: 7
                                radius: 4
                                color: theme.success
                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.25; duration: 900 }
                                    NumberAnimation { to: 1; duration: 900 }
                                }
                            }
                            Text {
                                text: qsTr("LOCAL")
                                color: theme.muted
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: theme.cyanSoft
                        border.color: theme.cyanLine
                        Text {
                            anchors.centerIn: parent
                            text: "V"
                            color: theme.cyan
                            font.bold: true
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#14202c"
            }

            // -------------------------------------------------- pages --
            StackLayout {
                id: pages
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: Math.max(0, root.pageOrder.indexOf(root.currentPage))

                // ======================================================== HOME
                Flickable {
                    id: homeFlick
                    contentWidth: width
                    contentHeight: homeColumn.implicitHeight + 60
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    ColumnLayout {
                        id: homeColumn
                        x: 34
                        y: 30
                        width: homeFlick.width - 68
                        spacing: 24

                        RowLayout {
                            Layout.fillWidth: true

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    text: qsTr("Your games. Your hardware. Your rules.")
                                    color: theme.text
                                    font.pixelSize: 29
                                    font.bold: true
                                }
                                Text {
                                    text: qsTr("A local-first gaming platform that puts your library back in your hands.")
                                    color: theme.muted
                                    font.pixelSize: 13
                                }
                            }

                            VoButton {
                                primary: true
                                implicitWidth: 150
                                implicitHeight: 44
                                text: qsTr("＋  Add Game")
                                onClicked: addGameDialog.open()
                            }
                        }

                        // Hero
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 220
                            radius: 22
                            color: "#0d151e"
                            border.color: "#1b2b3b"
                            clip: true

                            Rectangle {
                                width: 460; height: 460; radius: 230
                                x: parent.width - 250
                                y: -210
                                color: "#00e5ff0c"
                            }

                            Rectangle {
                                width: 2
                                height: parent.height - 48
                                x: 38
                                y: 24
                                color: theme.cyan
                            }

                            ColumnLayout {
                                anchors.left: parent.left
                                anchors.leftMargin: 68
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width * 0.58
                                spacing: 12

                                Text {
                                    text: qsTr("WELCOME BACK")
                                    color: theme.cyan
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.letterSpacing: 2
                                }

                                Text {
                                    text: root.gameCount > 0 ? qsTr("Ready to play.") : qsTr("Build your library.")
                                    color: theme.text
                                    font.pixelSize: 31
                                    font.bold: true
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.gameCount > 0
                                          ? qsTr("Pick a game and launch it directly from VoidOne.")
                                          : qsTr("Scan your PC or point VoidOne at a game's folder or executable.")
                                    color: theme.muted
                                    font.pixelSize: 13
                                    wrapMode: Text.WordWrap
                                }

                                RowLayout {
                                    spacing: 12
                                    VoButton {
                                        text: root.gameCount > 0 ? qsTr("Open Library") : qsTr("＋  Add Game")
                                        primary: root.gameCount === 0
                                        onClicked: {
                                            if (root.gameCount > 0)
                                                root.currentPage = "library"
                                            else
                                                addGameDialog.open()
                                        }
                                    }
                                    Text {
                                        text: qsTr("LOCAL • PRIVATE • YOURS")
                                        color: theme.dim
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 42
                                anchors.verticalCenter: parent.verticalCenter
                                text: "V"
                                color: "#00e5ff10"
                                font.pixelSize: 150
                                font.bold: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            StatCard {
                                Layout.fillWidth: true
                                label: qsTr("LIBRARY")
                                value: String(root.gameCount)
                                detail: qsTr("games ready")
                            }
                            StatCard {
                                Layout.fillWidth: true
                                label: qsTr("PLATFORM")
                                value: "LOCAL"
                                detail: qsTr("no account required")
                            }
                            StatCard {
                                Layout.fillWidth: true
                                label: qsTr("CONTROL")
                                value: "100%"
                                detail: qsTr("your library")
                            }
                        }

                        Text {
                            visible: root.gameCount > 0
                            text: qsTr("RECENTLY ADDED")
                            color: theme.muted
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1.8
                        }

                        // Shows only the first two rows' worth of games; the
                        // full list lives on the Library page.
                        GridView {
                            id: recentGrid
                            Layout.fillWidth: true
                            readonly property int columns: Math.max(1, Math.floor(width / 300))
                            readonly property int shown: Math.min(root.gameCount, columns * 2)
                            visible: shown > 0
                            Layout.preferredHeight: shown === 0 ? 0 : Math.ceil(shown / columns) * cellHeight
                            interactive: false
                            clip: true
                            cellWidth: Math.floor(width / columns)
                            cellHeight: 184
                            model: root.hasModel ? gameModel : null

                            delegate: GameCard {
                                required property var model
                                required property int index

                                width: recentGrid.cellWidth - 12
                                height: 168
                                gameId: model.id
                                gameName: model.name
                                exePath: model.exePath
                                iconPath: model.iconPath
                                platform: model.platform
                                source: model.source
                                favorite: model.favorite
                                playCount: model.playCount
                                itemIndex: index
                                compact: true
                                onLaunchRequested: function(path) { root.launchGame(path) }
                                onDetailsRequested: gameDetails.openFor(gameId, gameName, exePath, platform,
                                                                        source, model.workingDir, model.launchArgs,
                                                                        playCount, favorite)
                            }
                        }
                    }
                }

                // ===================================================== LIBRARY
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        spacing: 18

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    text: qsTr("Library")
                                    color: theme.text
                                    font.pixelSize: 28
                                    font.bold: true
                                }
                                Text {
                                    text: qsTr("Everything you play, in one place.")
                                    color: theme.muted
                                    font.pixelSize: 12
                                }
                            }

                            VoButton {
                                text: root.scanning ? qsTr("Scanning...") : qsTr("Scan PC")
                                enabled: !root.scanning
                                onClicked: root.startSteamScan()
                            }

                            VoButton {
                                primary: true
                                text: qsTr("＋ Add Game")
                                onClicked: addGameDialog.open()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#14202c"
                        }

                        // Grid and empty state are siblings in a plain Item:
                        // anchors on a Layout child are ignored (and warn).
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            GridView {
                                id: gameGrid
                                anchors.fill: parent
                                readonly property int columns: Math.max(1, Math.floor(width / 285))
                                cellWidth: Math.floor(width / columns)
                                cellHeight: 190
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.hasModel ? gameModel : null
                                ScrollBar.vertical: ScrollBar {}

                                delegate: GameCard {
                                    required property var model
                                    required property int index

                                    width: gameGrid.cellWidth - 14
                                    height: 174
                                    gameId: model.id
                                    gameName: model.name
                                    exePath: model.exePath
                                    iconPath: model.iconPath
                                    platform: model.platform
                                    source: model.source
                                    favorite: model.favorite
                                    playCount: model.playCount
                                    itemIndex: index
                                    onLaunchRequested: function(path) { root.launchGame(path) }
                                    onDetailsRequested: gameDetails.openFor(gameId, gameName, exePath, platform,
                                                                            source, model.workingDir, model.launchArgs,
                                                                            playCount, favorite)
                                }

                                footer: Item { width: gameGrid.width; height: 24 }
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: gameGrid.count === 0
                                spacing: 10

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "＋"
                                    color: theme.cyan
                                    font.pixelSize: 38
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: searchInput.text.length > 0 ? qsTr("No games match your search")
                                                                      : qsTr("Your library is empty")
                                    color: theme.text
                                    font.pixelSize: 18
                                    font.bold: true
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: searchInput.text.length > 0 ? qsTr("Try a different name.")
                                                                      : qsTr("Add an executable or choose a game folder.")
                                    color: theme.muted
                                    font.pixelSize: 12
                                }
                                VoButton {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: 6
                                    visible: searchInput.text.length === 0
                                    primary: true
                                    text: qsTr("＋ Add Game")
                                    onClicked: addGameDialog.open()
                                }
                            }
                        }
                    }
                }

                // ==================================================== ACTIVITY
                Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Activity")
                            color: theme.text
                            font.pixelSize: 28
                            font.bold: true
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Play history and platform events are coming next.")
                            color: theme.muted
                            font.pixelSize: 12
                        }
                    }
                }

                // ==================================================== SETTINGS
                Flickable {
                    id: settingsFlick
                    contentWidth: width
                    contentHeight: settingsColumn.implicitHeight + 64
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    ColumnLayout {
                        id: settingsColumn
                        x: 34
                        y: 30
                        width: settingsFlick.width - 68
                        spacing: 18

                        ColumnLayout {
                            spacing: 4
                            Text {
                                text: qsTr("Settings")
                                color: theme.text
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Text {
                                text: qsTr("Protect your save files and tune the platform.")
                                color: theme.muted
                                font.pixelSize: 12
                            }
                        }

                        SaveBackupView {
                            Layout.fillWidth: true
                            Layout.maximumWidth: 780
                        }
                    }
                }
            }
        }
    }

    // --------------------------------------------------------------- toast --
    // Parented to the overlay so it stays readable above modal dialogs.
    Rectangle {
        id: toastBox
        parent: Overlay.overlay
        anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
        anchors.bottom: parent ? parent.bottom : undefined
        anchors.bottomMargin: 24
        width: Math.min(460, (parent ? parent.width : 460) - 40)
        height: 48
        radius: 13
        color: "#101a24f5"
        border.color: "#203243"
        opacity: 0
        visible: opacity > 0
        z: 1000

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10
            Rectangle {
                Layout.preferredWidth: 7
                Layout.preferredHeight: 7
                radius: 4
                color: root.toastError ? theme.danger : theme.cyan
            }
            Text {
                id: toast
                Layout.fillWidth: true
                color: theme.text
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }
        }

        SequentialAnimation {
            id: toastAnimation
            NumberAnimation { target: toastBox; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 2800 }
            NumberAnimation { target: toastBox; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InCubic }
        }
    }

    GameDetailsDialog {
        id: gameDetails
        onNotificationRequested: function(message, isError) { root.showNotification(message, isError) }
    }

    AddGameDialog {
        id: addGameDialog
        onNotificationRequested: function(message, isError) { root.showNotification(message, isError) }
    }

    Connections {
        target: steamScanner
        function onScanCompleted(count) {
            root.scanning = false
            scanWatchdog.stop()
            gameModel.loadGamesFromDatabase()
            root.showNotification(qsTr("Steam scan complete: ") + count + qsTr(" games found."), false)
        }
        function onScanFailed(message) {
            root.scanning = false
            scanWatchdog.stop()
            root.showNotification(message, true)
        }
    }

    // ---------------------------------------------------- inline components --
    // Self-contained on purpose: inline components must not depend on ids of
    // the surrounding file.

    component VoButton: Button {
        id: vb
        property bool primary: false
        hoverEnabled: true
        implicitHeight: 38
        leftPadding: 18
        rightPadding: 18
        font.pixelSize: 12
        font.bold: true

        background: Rectangle {
            radius: 10
            color: !vb.enabled ? "#141f2a"
                 : vb.primary ? (vb.down ? "#00b8ce" : (vb.hovered ? "#19eaff" : "#00e5ff"))
                              : (vb.down ? "#16222e" : (vb.hovered ? "#14202c" : "#101a24"))
            border.color: vb.primary ? "transparent" : (vb.hovered && vb.enabled ? "#00e5ff55" : "#263a4c")
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        contentItem: Text {
            text: vb.text
            font: vb.font
            color: !vb.enabled ? "#4a5c6e" : (vb.primary ? "#041015" : "#e9f2f8")
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    component StatCard: Rectangle {
        id: card
        property string label: ""
        property string value: ""
        property string detail: ""

        implicitHeight: 92
        radius: 15
        color: "#0b1118"
        border.color: "#172533"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 15
            spacing: 3
            Text {
                text: card.label
                color: "#415365"
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 1.3
            }
            Text {
                text: card.value
                color: "#eef5fa"
                font.pixelSize: 22
                font.bold: true
            }
            Text {
                text: card.detail
                color: "#74889c"
                font.pixelSize: 10
            }
        }
    }
}
