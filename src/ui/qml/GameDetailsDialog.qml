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

    title: dialog.gameName !== "" ? dialog.gameName : Locale.t("details.title")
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
            notify(Locale.t("toast.error"), "error")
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
        gameModel.updateLaunchOptions(gameId, argsField.text, dirField.text)
        dialog.notify(Locale.t("details.saved"), "success")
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
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                VoBadge {
                    visible: dialog.hidden
                    text: Locale.t("card.hidden")
                    tone: "warning"
                }

                VoIconButton {
                    toggle: true
                    selected: dialog.favorite
                    iconName: dialog.favorite ? "star-filled" : "star"
                    tooltip: Locale.t("a11y.favorite")
                    onClicked: {
                        dialog.favorite = !dialog.favorite
                        dialog.favoriteToggled(dialog.gameId, dialog.favorite)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: Locale.t("details.lastPlayed") + ": "
                      + (dialog.lastPlayed > 0
                         ? VoUtil.relativeTime(dialog.lastPlayed)
                         : Locale.t("common.never"))
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
            }

            Text {
                Layout.fillWidth: true
                text: Locale.t("details.playCount") + ": " + Locale.num(dialog.playCount)
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textSecondary
                horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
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
                text: Locale.t("details.notFound")
                wrapMode: Text.WordWrap
                font.family: Theme.type.family
                font.pixelSize: Theme.type.caption
                color: Theme.color.textPrimary
                horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
            }
        }
    }

    // ------------------------------------------------------------------- tabs
    Row {
        spacing: Theme.space.sm

        VoChip {
            text: Locale.t("details.tab.overview")
            selected: dialog.tab === 0
            onClicked: dialog.tab = 0
        }

        VoChip {
            text: Locale.t("details.tab.launch")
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
            label: Locale.t("details.platform")
            value: dialog.platform
        }

        VoInfoRow {
            width: parent.width
            label: Locale.t("details.source")
            value: dialog.source
        }

        VoInfoRow {
            width: parent.width
            label: Locale.t("details.executable")
            value: dialog.exePath

            VoIconButton {
                iconName: "folder-open"
                tooltip: Locale.t("action.openFolder")
                onClicked: dialog.openFolderRequested(dialog.exePath)
            }
        }

        VoInfoRow {
            width: parent.width
            label: Locale.t("details.workingDir")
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
            label: Locale.t("details.launchArgs")
            placeholder: Locale.t("details.argsPlaceholder")
            helper: Locale.t("details.argsHelp")
        }

        VoTextField {
            id: dirField
            width: parent.width
            label: Locale.t("details.workingDir")
            placeholder: VoUtil.dirName(dialog.exePath)
            helper: Locale.t("details.workdirHelp")
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space.sm

            Item { Layout.fillWidth: true }

            VoButton {
                text: Locale.t("details.saveOptions")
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
            text: Locale.t("action.play")
            enabled: dialog.exists
            onClicked: {
                dialog.close()
                dialog.launchRequested(dialog.exePath, dialog.gameName)
            }
        }

        VoButton {
            text: Locale.t("action.openFolder")
            onClicked: dialog.openFolderRequested(dialog.exePath)
        }

        Item { Layout.fillWidth: true }

        VoButton {
            text: dialog.hidden ? Locale.t("action.unhide") : Locale.t("action.hide")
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
            text: Locale.t("action.remove")
            onClicked: {
                dialog.close()
                dialog.removeRequested(dialog.gameId, dialog.gameName)
            }
        }
    }
}
