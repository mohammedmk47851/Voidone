import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Details for one game: what it is, where it lives, and the two launch options
  VoidOne actually stores. Actions are the same everywhere else in the app; this
  dialog only forwards them so confirmations stay in one place.
*/
VoDialog {
    id: dialog

    title: dialog.gameName !== "" ? dialog.gameName : VoLocale.t("details.title")
    subtitle: dialog.platform + (dialog.source !== "" ? " · " + dialog.source : "")
    iconName: "library"
    preferredWidth: 720
    maxBodyHeight: 560

    property int gameId: -1
    property string gameName: ""
    property string exePath: ""
    property string iconPath: ""
    property string platform: ""
    property string source: ""
    property string workingDir: ""
    property string launchArgs: ""
    property int playCount: 0
    property double lastPlayed: 0
    property bool favorite: false
    property bool hidden: false
    property bool exists: true
    property int tab: 0

    signal notify(string message, string kind)
    signal launchRequested(string exePath, string name)
    signal favoriteToggled(int id, bool favorite)
    signal hideRequested(int id, string name)
    signal unhideRequested(int id)
    signal removeRequested(int id, string name)
    signal openFolderRequested(string path)

    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null

    function openFor(id) {
        if (!hasModel)
            return
        var game = gameModel.getGameDetails(id)
        if (!game || game.id === undefined) {
            notify(VoLocale.t("toast.error"), "error")
            return
        }
        gameId = game.id
        gameName = String(game.name || "")
        exePath = String(game.exePath || "")
        iconPath = String(game.iconPath || "")
        platform = String(game.platform || "")
        source = String(game.source || "")
        workingDir = String(game.workingDir || "")
        launchArgs = String(game.launchArgs || "")
        playCount = Number(game.playCount || 0)
        lastPlayed = Number(game.lastPlayed || 0)
        favorite = game.favorite === true
        hidden = game.hidden === true
        exists = game.exists !== false
        tab = 0
        argsField.text = launchArgs
        dirField.text = workingDir
        dialog.open()
    }

    function saveOptions() {
        if (!hasModel || gameId < 0)
            return
        var args = argsField.text
        var workDir = dirField.text
        gameModel.updateLaunchOptions(gameId, args, workDir)
        // updateLaunchOptions returns void; confirm the stored values by reading
        // the record back so database failures are not reported as success.
        var saved = gameModel.getGameDetails(gameId)
        var ok = saved && saved.id !== undefined
                 && String(saved.launchArgs || "") === args
                 && String(saved.workingDir || "") === workDir
        if (ok) {
            dialog.launchArgs = args
            dialog.workingDir = workDir
            dialog.notify(VoLocale.t("details.saved"), "success")
        } else {
            console.warn("Could not save launch options for game", gameId)
            dialog.notify(VoLocale.t("details.saveFailed"), "error")
        }
    }

    // --------------------------------------------------------------- header art
    RowLayout {
        width: parent.width
        spacing: Theme.space.xl

        VoArtwork {
            Layout.preferredWidth: 104
            Layout.preferredHeight: 138
            Layout.alignment: Qt.AlignTop
            name: dialog.gameName
            iconPath: dialog.iconPath
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space.sm

                Text {
                    Layout.fillWidth: true
                    text: dialog.gameName
                    elide: Text.ElideRight
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.title
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }

                VoBadge {
                    visible: dialog.hidden
                    text: VoLocale.t("card.hidden")
                    tone: "warning"
                }

                VoIconButton {
                    toggle: true
                    selected: dialog.favorite
                    iconName: dialog.favorite ? "star-filled" : "star"
                    tooltip: VoLocale.t("a11y.favorite")
                    onClicked: {
                        dialog.favorite = !dialog.favorite
                        dialog.favoriteToggled(dialog.gameId, dialog.favorite)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: VoLocale.t("details.lastPlayedValue",
                                 dialog.lastPlayed > 0
                                 ? VoUtil.relativeTime(dialog.lastPlayed)
                                 : VoLocale.t("common.never"))
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                horizontalAlignment: Text.AlignLeft
            }

            Text {
                Layout.fillWidth: true
                text: VoLocale.t("details.playCountValue", VoLocale.num(dialog.playCount))
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                horizontalAlignment: Text.AlignLeft
            }
        }
    }

    Rectangle {
        width: parent.width
        height: missingText.implicitHeight + 2 * Theme.space.md
        visible: !dialog.exists
        radius: Theme.radius.sm
        color: Theme.color.dangerSoft
        border.width: 1
        border.color: Theme.color.danger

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
                id: missingText
                Layout.fillWidth: true
                text: VoLocale.t("details.notFound")
                wrapMode: Text.WordWrap
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textPrimary
                horizontalAlignment: Text.AlignLeft
            }
        }
    }

    // ------------------------------------------------------------------- tabs
    Row {
        spacing: Theme.space.sm

        VoChip {
            text: VoLocale.t("details.tab.overview")
            selected: dialog.tab === 0
            onClicked: dialog.tab = 0
        }

        VoChip {
            text: VoLocale.t("details.tab.launch")
            selected: dialog.tab === 1
            onClicked: dialog.tab = 1
        }
    }

    // --------------------------------------------------------------- overview
    Column {
        width: parent.width
        spacing: Theme.space.md
        visible: dialog.tab === 0

        VoInfoRow {
            width: parent.width
            label: VoLocale.t("details.platform")
            value: dialog.platform
        }

        VoInfoRow {
            width: parent.width
            label: VoLocale.t("details.source")
            value: dialog.source
        }

        VoInfoRow {
            width: parent.width
            label: VoLocale.t("details.executable")
            value: dialog.exePath

            VoIconButton {
                iconName: "folder-open"
                tooltip: VoLocale.t("action.openFolder")
                onClicked: dialog.openFolderRequested(dialog.exePath)
            }
        }

        VoInfoRow {
            width: parent.width
            label: VoLocale.t("details.workingDir")
            value: dialog.workingDir !== "" ? dialog.workingDir
                                            : VoUtil.dirName(dialog.exePath)
        }
    }

    // --------------------------------------------------------- launch options
    Column {
        width: parent.width
        spacing: Theme.space.md
        visible: dialog.tab === 1

        VoTextField {
            id: argsField
            width: parent.width
            label: VoLocale.t("details.launchArgs")
            placeholder: VoLocale.t("details.argsPlaceholder")
            helper: VoLocale.t("details.argsHelp")
        }

        VoTextField {
            id: dirField
            width: parent.width
            label: VoLocale.t("details.workingDir")
            placeholder: VoUtil.dirName(dialog.exePath)
            helper: VoLocale.t("details.workdirHelp")
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space.sm

            Item { Layout.fillWidth: true }

            VoButton {
                text: VoLocale.t("details.saveOptions")
                onClicked: dialog.saveOptions()
            }
        }
    }

    // ---------------------------------------------------------------- actions
    RowLayout {
        width: parent.width
        spacing: Theme.space.sm

        VoButton {
            variant: "primary"
            iconName: "play-dark"
            text: VoLocale.t("action.play")
            enabled: dialog.exists
            onClicked: {
                dialog.close()
                dialog.launchRequested(dialog.exePath, dialog.gameName)
            }
        }

        VoButton {
            text: VoLocale.t("action.openFolder")
            onClicked: dialog.openFolderRequested(dialog.exePath)
        }

        Item { Layout.fillWidth: true }

        VoButton {
            text: dialog.hidden ? VoLocale.t("action.unhide") : VoLocale.t("action.hide")
            onClicked: {
                dialog.close()
                if (dialog.hidden)
                    dialog.unhideRequested(dialog.gameId)
                else
                    dialog.hideRequested(dialog.gameId, dialog.gameName)
            }
        }

        VoButton {
            variant: "danger"
            text: VoLocale.t("action.remove")
            onClicked: {
                dialog.close()
                dialog.removeRequested(dialog.gameId, dialog.gameName)
            }
        }
    }
}
