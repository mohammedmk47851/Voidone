import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Save protection.

  Configuration is persisted through BackupSettings, while the backup manager
  remains the only component that touches files. Backups and restores are
  synchronous in the backend, so the UI paints a busy state first and only then
  calls in (see deferTimer) instead of blocking with no feedback.
*/
Item {
    id: page

    property string busy: ""              // "" | "backup" | "restore"
    property string pendingRestore: ""
    property string failureAction: ""     // "" | "backup" | "restore"
    property string rollbackPath: ""
    property var backupList: []

    readonly property bool dialogOpen: restoreConfirm.opened
    readonly property string failureText: failureAction === "restore"
                                          ? VoLocale.t("saves.restoreFailed")
                                          : VoLocale.t("saves.failed")

    signal notify(string message, string kind)

    readonly property bool hasManager: typeof saveBackupManager !== "undefined"
                                        && saveBackupManager !== null
    readonly property string saveDir: BackupSettings.saveDir
    readonly property string backupDir: BackupSettings.backupDir
    readonly property bool pathsReady: saveDir !== "" && backupDir !== ""
    readonly property bool busyAny: busy !== ""
    readonly property bool busyBackup: busy === "backup"
    readonly property bool busyRestore: busy === "restore"
    readonly property bool protectedNow: pathsReady && backupList.length > 0

    readonly property string statusLabel: protectedNow
                                          ? VoLocale.t("saves.configured")
                                          : (pathsReady ? VoLocale.t("home.noBackupYet")
                                                        : VoLocale.t("saves.notConfigured"))
    readonly property string statusTone: protectedNow ? "success"
                                                       : (pathsReady ? "warning" : "neutral")
    readonly property string lastBackupLabel: backupList.length > 0
                                              ? VoUtil.dateTime(backupList[0].created)
                                              : VoLocale.t("common.never")

    function refresh() {
        if (!hasManager || backupDir === "") {
            backupList = []
            return
        }
        backupList = saveBackupManager.listBackups(backupDir)
    }

    function applyConfiguration() {
        if (!hasManager)
            return
        saveBackupManager.configureAutoSave(saveDir, backupDir)
        saveBackupManager.autoSaveIntervalSeconds = Math.max(60, BackupSettings.intervalMinutes * 60)
        saveBackupManager.maxBackups = BackupSettings.maxBackups
        saveBackupManager.autoSaveEnabled = pathsReady && BackupSettings.autoSave
    }

    function validate() {
        if (!pathsReady) {
            notify(VoLocale.t("saves.pathsRequired"), "error")
            return false
        }
        if (VoUtil.overlap(saveDir, backupDir)) {
            notify(VoLocale.t("saves.overlap"), "error")
            return false
        }
        return true
    }

    function startBackup() {
        if (!validate() || !hasManager)
            return
        failureAction = ""
        busy = "backup"
        deferTimer.action = "backup"
        deferTimer.restart()
    }

    function restoreLatest() {
        if (!pathsReady) {
            notify(VoLocale.t("saves.pathsRequired"), "error")
            return
        }
        var latest = hasManager ? saveBackupManager.latestBackupPath(backupDir) : ""
        if (latest === "") {
            notify(VoLocale.t("saves.noBackups"), "error")
            return
        }
        requestRestore(latest)
    }

    function requestRestore(path) {
        if (!validate() || !path || path === "")
            return
        if (VoUtil.overlap(path, saveDir)) {
            notify(VoLocale.t("saves.overlap"), "error")
            return
        }
        pendingRestore = path
        restoreConfirm.open()
    }

    function openBackupFolder() {
        if (backupDir === "")
            return
        if (!VoUtil.openFolder(backupDir))
            notify(VoLocale.t("saves.openFailed"), "error")
    }

    function openRollbackFolder() {
        if (rollbackPath === "")
            return
        if (!VoUtil.openFolder(rollbackPath))
            notify(VoLocale.t("saves.openFailed"), "error")
    }

    function backupMeta(item) {
        var parts = []
        if (item.fileCount >= 0)
            parts.push(VoLocale.t("saves.files", VoLocale.num(item.fileCount)))
        if (item.sizeBytes >= 0)
            parts.push(VoUtil.formatBytes(item.sizeBytes))
        return parts.length > 0 ? parts.join(" · ") : VoLocale.t("saves.sizeUnknown")
    }

    Component.onCompleted: {
        applyConfiguration()
        refresh()
    }

    onVisibleChanged: {
        if (visible)
            refresh()
    }

    Connections {
        target: page.hasManager ? saveBackupManager : null

        function onBackupCompleted(success, message) {
            var action = page.busy
            page.busy = ""
            page.failureAction = success ? "" : (action === "restore" ? "restore" : "backup")
            if (!success)
                console.warn("Save protection failed:", action || "auto", message)
            page.refresh()

            // Background auto-saves must not raise a toast every interval.
            if (action === "")
                return

            if (action === "restore")
                page.notify(success ? VoLocale.t("saves.restored")
                                    : VoLocale.t("saves.restoreFailed"),
                            success ? "success" : "error")
            else
                page.notify(success ? VoLocale.t("saves.created")
                                    : VoLocale.t("saves.failed"),
                            success ? "success" : "error")
        }

        function onRollbackPreserved(path) {
            page.rollbackPath = path
        }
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
            spacing: Theme.space.lg

            // ---------------------------------------------------------- header
            RowLayout {
                width: parent.width
                spacing: Theme.space.md

                Column {
                    Layout.fillWidth: true
                    spacing: Theme.space.xs

                    Text {
                        width: parent.width
                        text: VoLocale.t("saves.title")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.display
                        font.weight: Theme.type.weightSemibold
                        color: Theme.color.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    Text {
                        width: parent.width
                        text: VoLocale.t("saves.subtitle")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.body
                        color: Theme.color.textSecondary
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignLeft
                    }
                }

                VoBadge {
                    Layout.alignment: Qt.AlignVCenter
                    text: page.statusLabel
                    tone: page.statusTone
                }

                VoButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: VoLocale.t("saves.restoreLatest")
                    enabled: !page.busyAny && page.pathsReady && page.backupList.length > 0
                    onClicked: page.restoreLatest()
                }

                VoButton {
                    Layout.alignment: Qt.AlignVCenter
                    variant: "primary"
                    text: page.busyBackup ? VoLocale.t("saves.backingUp")
                                          : VoLocale.t("saves.backupNow")
                    enabled: !page.busyAny
                    onClicked: page.startBackup()
                }
            }

            // ------------------------------------------------------ busy strip
            Rectangle {
                width: parent.width
                height: 40
                visible: page.busyAny
                radius: Theme.radius.sm
                color: Theme.color.accentSoft
                border.width: 1
                border.color: Theme.color.accent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.space.md
                    anchors.rightMargin: Theme.space.md
                    spacing: Theme.space.sm

                    VoIcon {
                        id: busyIcon
                        name: "refresh"
                        iconSize: Theme.size.iconSm

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                            running: page.busyAny
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: page.busyRestore ? VoLocale.t("saves.restoring")
                                               : VoLocale.t("saves.backingUp")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    Text {
                        text: VoLocale.t("saves.busyNote")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textSecondary
                        horizontalAlignment: Text.AlignLeft
                    }
                }
            }

            // ---------------------------------------------------- failure note
            Rectangle {
                width: parent.width
                height: failureText.implicitHeight + 2 * Theme.space.md
                visible: page.failureAction !== ""
                radius: Theme.radius.sm
                color: Theme.color.dangerSoft
                border.width: 1
                border.color: Theme.color.danger

                Text {
                    id: failureText
                    anchors.fill: parent
                    anchors.margins: Theme.space.md
                    text: page.failureText
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            // ----------------------------------------------------------- stats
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
                        label: VoLocale.t("saves.statusLabel")
                        value: page.statusLabel
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.color.borderSubtle
                    }

                    VoStat {
                        Layout.fillWidth: true
                        label: VoLocale.t("saves.lastBackup")
                        value: page.lastBackupLabel
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.color.borderSubtle
                    }

                    VoStat {
                        Layout.fillWidth: true
                        label: VoLocale.t("saves.totalBackups")
                        value: VoLocale.num(page.backupList.length)
                    }
                }
            }

            // --------------------------------------------------- rollback note
            Rectangle {
                width: parent.width
                height: rollbackText.implicitHeight + 2 * Theme.space.md
                visible: page.rollbackPath !== ""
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
                        name: "shield"
                        iconSize: Theme.size.iconSm
                    }

                    Text {
                        id: rollbackText
                        Layout.fillWidth: true
                        text: VoLocale.t("saves.rollbackKept", page.rollbackPath)
                        wrapMode: Text.WordWrap
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textPrimary
                        horizontalAlignment: Text.AlignLeft
                    }

                    VoButton {
                        size: "sm"
                        text: VoLocale.t("action.openFolder")
                        onClicked: page.openRollbackFolder()
                    }
                }
            }

            // --------------------------------------------------------- folders
            VoSection {
                width: parent.width
                title: VoLocale.t("saves.folders")
                description: VoLocale.t("saves.foldersHelp")

                VoPathField {
                    width: parent.width
                    label: VoLocale.t("saves.saveFolder")
                    path: page.saveDir
                    placeholder: "C:\\Users\\you\\Documents\\My Games\\Saves"
                    helper: VoLocale.t("saves.saveFolderHelp")
                    onPathEdited: {
                        BackupSettings.setSaveDir(value)
                        page.applyConfiguration()
                    }
                    onPathChosen: {
                        BackupSettings.setSaveDir(value)
                        page.applyConfiguration()
                    }
                }

                VoPathField {
                    width: parent.width
                    label: VoLocale.t("saves.destination")
                    path: page.backupDir
                    placeholder: "D:\\VoidOneBackups"
                    helper: VoLocale.t("saves.destinationHelp")
                    onPathEdited: {
                        BackupSettings.setBackupDir(value)
                        page.applyConfiguration()
                        page.refresh()
                    }
                    onPathChosen: {
                        BackupSettings.setBackupDir(value)
                        page.applyConfiguration()
                        page.refresh()
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Item { Layout.fillWidth: true }

                    VoButton {
                        text: VoLocale.t("saves.openDest")
                        enabled: page.backupDir !== ""
                        onClicked: page.openBackupFolder()
                    }
                }
            }

            // -------------------------------------------------------- schedule
            VoSection {
                width: parent.width
                title: VoLocale.t("saves.schedule")

                VoSwitch {
                    width: parent.width
                    checked: BackupSettings.autoSave
                    label: VoLocale.t("saves.auto")
                    description: VoLocale.t("saves.autoHelp")
                    onToggled: {
                        if (checked && !page.pathsReady) {
                            checked = Qt.binding(function () { return BackupSettings.autoSave })
                            page.notify(VoLocale.t("saves.pathsRequired"), "error")
                            return
                        }
                        BackupSettings.setAutoSave(checked)
                        page.applyConfiguration()
                        // Restore the declarative binding after the user edit.
                        checked = Qt.binding(function () { return BackupSettings.autoSave })
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Text {
                        Layout.preferredWidth: 110
                        text: VoLocale.t("saves.interval")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textSecondary
                        horizontalAlignment: Text.AlignLeft
                    }

                    Repeater {
                        model: [5, 15, 30, 60, 120]

                        VoChip {
                            text: VoLocale.t("saves.intervalMinutes", VoLocale.num(modelData))
                            selected: BackupSettings.intervalMinutes === modelData
                            onClicked: {
                                BackupSettings.setIntervalMinutes(modelData)
                                page.applyConfiguration()
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Text {
                        Layout.preferredWidth: 110
                        text: VoLocale.t("saves.retention")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textSecondary
                        horizontalAlignment: Text.AlignLeft
                    }

                    Repeater {
                        model: [5, 10, 20, 50]

                        VoChip {
                            text: VoLocale.t("saves.retentionCount", VoLocale.num(modelData))
                            selected: BackupSettings.maxBackups === modelData
                            onClicked: {
                                BackupSettings.setMaxBackups(modelData)
                                page.applyConfiguration()
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("saves.retentionHelp")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textTertiary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            // ------------------------------------------------------------ list
            VoSection {
                width: parent.width
                title: VoLocale.t("saves.list")

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Text {
                        Layout.fillWidth: true
                        text: VoLocale.t("saves.retentionCount",
                                       VoLocale.num(page.backupList.length))
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textTertiary
                        horizontalAlignment: Text.AlignLeft
                    }

                    VoIconButton {
                        iconName: "refresh"
                        tooltip: VoLocale.t("saves.refresh")
                        onClicked: page.refresh()
                    }
                }

                Text {
                    width: parent.width
                    visible: page.backupList.length === 0
                    text: VoLocale.t("saves.listEmpty")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Text.AlignLeft
                }

                Column {
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: page.backupList

                        Item {
                            width: parent.width
                            height: 64

                            RowLayout {
                                anchors.fill: parent
                                spacing: Theme.space.md

                                Column {
                                    Layout.fillWidth: true
                                    spacing: Theme.space.xxs

                                    Text {
                                        width: parent.width
                                        text: VoUtil.dateTime(modelData.created)
                                        font.family: Theme.type.family
                                        font.pixelSize: Theme.type.body
                                        font.weight: Theme.type.weightSemibold
                                        color: Theme.color.textPrimary
                                        horizontalAlignment: Text.AlignLeft
                                    }

                                    Text {
                                        width: parent.width
                                        text: page.backupMeta(modelData)
                                        font.family: Theme.type.family
                                        font.pixelSize: Theme.type.caption
                                        color: Theme.color.textSecondary
                                        horizontalAlignment: Text.AlignLeft
                                    }
                                }

                                VoBadge {
                                    opacity: index === 0 ? 1.0 : 0.0
                                    text: VoLocale.t("saves.latest")
                                    tone: "accent"
                                }

                                VoButton {
                                    size: "sm"
                                    text: VoLocale.t("action.restore")
                                    enabled: !page.busyAny
                                    onClicked: page.requestRestore(modelData.path)
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: Theme.color.borderSubtle
                                visible: index < page.backupList.length - 1
                            }
                        }
                    }
                }
            }
        }
    }

    VoConfirmDialog {
        id: restoreConfirm
        title: VoLocale.t("saves.restoreTitle")
        subtitle: page.pendingRestore !== "" ? VoUtil.baseName(page.pendingRestore) : ""
        message: VoLocale.t("saves.restoreBody", page.saveDir)
        confirmText: VoLocale.t("saves.restoreConfirm")
        destructive: true
        onConfirmed: {
            restoreConfirm.close()
            page.busy = "restore"
            deferTimer.action = "restore"
            deferTimer.restart()
        }
    }

    Timer {
        id: deferTimer
        interval: 60
        repeat: false
        property string action: ""

        onTriggered: {
            if (!page.hasManager) {
                page.busy = ""
                return
            }
            if (action === "backup")
                saveBackupManager.createBackup(page.saveDir, page.backupDir)
            else if (action === "restore")
                saveBackupManager.restoreBackup(page.pendingRestore, page.saveDir)
            action = ""
        }
    }
}
