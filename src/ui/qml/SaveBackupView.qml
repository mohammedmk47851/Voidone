import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as NativeDialogs
import QtCore

Rectangle {
    id: root

    implicitWidth: 640
    implicitHeight: content.implicitHeight + 48
    radius: 16
    color: "#0b1118"
    border.width: 1
    border.color: "#172533"

    property string saveDirPath: ""
    property string backupDestinationPath: ""
    property string pendingRestorePath: ""

    readonly property bool isFa: typeof trManager !== "undefined" && trManager !== null
                                 && trManager.currentLanguage === "fa"
    readonly property bool pathsReady: saveDirPath.trim().length > 0 && backupDestinationPath.trim().length > 0

    // Persian layout flows right-to-left.
    LayoutMirroring.enabled: isFa
    LayoutMirroring.childrenInherit: true

    function t(en, fa) { return isFa ? fa : en }

    // QUrl (from the folder dialog) -> plain local path.
    function toLocalPath(u) {
        var s = u.toString()
        if (s.indexOf("file://") !== 0)
            return s
        s = s.substring(7)
        if (/^\/[A-Za-z]:/.test(s))
            s = s.substring(1)
        else if (s.charAt(0) !== "/")
            s = "//" + s
        try { s = decodeURIComponent(s) } catch (e) { }
        return s
    }

    function setStatus(kind, message) {
        statusText.text = message
        statusText.color = kind === "ok" ? "#38d996"
                         : kind === "warn" ? "#f5a524"
                         : kind === "error" ? "#ff5f70"
                         : "#8fb4c4"
    }

    function normalizePaths() {
        saveDirPath = saveDirPath.trim()
        backupDestinationPath = backupDestinationPath.trim()
    }

    // Returns true when both paths are present, otherwise explains what is missing.
    function requirePaths() {
        normalizePaths()
        if (pathsReady)
            return true
        setStatus("warn", t("Status: Enter both save and backup paths",
                            "وضعیت: مسیر سیو و مقصد بکاپ را وارد کنید"))
        return false
    }

    function applyConfiguration() {
        normalizePaths()
        store.saveDir = saveDirPath
        store.backupDir = backupDestinationPath
        store.interval = intervalSpinBox.value
        store.autoSave = autoSaveSwitch.checked

        if (typeof saveBackupManager === "undefined" || saveBackupManager === null)
            return
        if (pathsReady) {
            saveBackupManager.configureAutoSave(saveDirPath, backupDestinationPath)
            saveBackupManager.autoSaveIntervalSeconds = intervalSpinBox.value
        }
        saveBackupManager.autoSaveEnabled = autoSaveSwitch.checked && pathsReady
    }

    // Remember the settings between launches (QSettings, keyed by org/app name).
    Settings {
        id: store
        category: "SaveBackup"
        property string saveDir: ""
        property string backupDir: ""
        property int interval: 30
        property bool autoSave: false
    }

    Component.onCompleted: {
        saveDirPath = store.saveDir
        backupDestinationPath = store.backupDir
        intervalSpinBox.value = Math.min(3600, Math.max(5, store.interval))
        autoSaveSwitch.checked = store.autoSave && pathsReady
        if (pathsReady)
            applyConfiguration()
    }

    Connections {
        target: typeof saveBackupManager !== "undefined" ? saveBackupManager : null
        function onBackupCompleted(success, message) {
            root.setStatus(success ? "ok" : "error", message)
        }
    }

    // ------------------------------------------------------------- pickers --

    NativeDialogs.FolderDialog {
        id: saveFolderDialog
        title: root.t("Choose the game's save folder", "پوشه سیو بازی را انتخاب کنید")
        onAccepted: {
            root.saveDirPath = root.toLocalPath(selectedFolder)
            root.applyConfiguration()
        }
    }

    NativeDialogs.FolderDialog {
        id: backupFolderDialog
        title: root.t("Choose where backups are stored", "مقصد ذخیره بکاپ را انتخاب کنید")
        onAccepted: {
            root.backupDestinationPath = root.toLocalPath(selectedFolder)
            root.applyConfiguration()
        }
    }

    // Restoring overwrites the save folder, so always ask first.
    EnterpriseDialog {
        id: restoreConfirm
        onConfirmed: {
            root.setStatus("info", root.t("Status: Restoring backup...", "وضعیت: در حال بازگردانی بکاپ..."))
            saveBackupManager.restoreBackup(root.pendingRestorePath, root.saveDirPath)
        }
    }

    // ------------------------------------------------------------- content --

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 24
        spacing: 18

        // Header + language toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 4
                Layout.preferredHeight: 22
                radius: 2
                color: "#00e5ff"
            }

            Text {
                Layout.fillWidth: true
                text: root.t("Save Backup & Auto-Save", "پشتیبان‌گیری و ذخیره خودکار سیو")
                color: "#eef5fa"
                font.pixelSize: 18
                font.bold: true
                elide: Text.ElideRight
            }

            VoButton {
                text: root.isFa ? "EN / English" : "FA / فارسی"
                onClicked: trManager.currentLanguage = root.isFa ? "en" : "fa"
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#14202c"
        }

        // Auto-save switch
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: root.t("Enable real-time auto-save", "فعال‌سازی ذخیره خودکار لحظه‌ای")
                    color: "#d9e4ec"
                    font.pixelSize: 13
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    Layout.fillWidth: true
                    text: root.t("Backs up your saves in the background at the interval below.",
                                 "سیوها را در بازه زمانی زیر در پس‌زمینه بکاپ می‌گیرد.")
                    color: "#62788c"
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }

            Switch {
                id: autoSaveSwitch
                checked: false
                onToggled: {
                    if (checked && !root.pathsReady) {
                        checked = false
                        root.setStatus("warn", root.t("Status: Set both folders before enabling auto-save",
                                                      "وضعیت: قبل از فعال‌سازی، هر دو مسیر را تعیین کنید"))
                        return
                    }
                    root.applyConfiguration()
                    root.setStatus(checked ? "ok" : "info",
                                   checked ? root.t("Status: Auto-save enabled", "وضعیت: ذخیره خودکار فعال شد")
                                           : root.t("Status: Auto-save disabled", "وضعیت: ذخیره خودکار غیرفعال شد"))
                }
                indicator: Rectangle {
                    implicitWidth: 48
                    implicitHeight: 26
                    x: autoSaveSwitch.leftPadding
                    y: (autoSaveSwitch.height - height) / 2
                    radius: 13
                    color: autoSaveSwitch.checked ? "#00e5ff" : "#1a222d"
                    border.color: autoSaveSwitch.checked ? "#00e5ff" : "#2a3a4a"

                    Rectangle {
                        y: 3
                        x: autoSaveSwitch.checked ? parent.width - width - 3 : 3
                        width: 20
                        height: 20
                        radius: 10
                        color: autoSaveSwitch.checked ? "#041015" : "#7f93a7"
                        Behavior on x { NumberAnimation { duration: 120 } }
                    }
                }
            }
        }

        // Interval
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: root.t("Interval (seconds)", "بازه زمانی (ثانیه)")
                color: "#d9e4ec"
                font.pixelSize: 13
                font.bold: true
            }

            SpinBox {
                id: intervalSpinBox
                from: 5
                to: 3600
                value: 30
                stepSize: 5
                editable: true
                Layout.preferredWidth: 140
                palette.text: "#eaf2f8"
                palette.base: "#080c12"
                palette.mid: "#1b2735"
                palette.button: "#101a24"
                palette.buttonText: "#00e5ff"
                palette.window: "#0b1118"
                onValueModified: root.applyConfiguration()
            }
        }

        // Save folder
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: root.t("Save folder", "مسیر سیو بازی")
                color: "#8da2b5"
                font.pixelSize: 12
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                VoField {
                    Layout.fillWidth: true
                    placeholderText: root.t("e.g. C:\\Users\\you\\Documents\\My Games\\Saves",
                                            "مثال: C:\\Users\\you\\Documents\\My Games\\Saves")
                    text: root.saveDirPath
                    onEditingFinished: {
                        root.saveDirPath = text.trim()
                        root.applyConfiguration()
                    }
                }

                VoButton {
                    text: root.t("Browse…", "انتخاب…")
                    onClicked: saveFolderDialog.open()
                }
            }
        }

        // Backup destination
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: root.t("Backup destination", "مقصد بکاپ")
                color: "#8da2b5"
                font.pixelSize: 12
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                VoField {
                    Layout.fillWidth: true
                    placeholderText: root.t("e.g. D:\\VoidOneBackups", "مثال: D:\\VoidOneBackups")
                    text: root.backupDestinationPath
                    onEditingFinished: {
                        root.backupDestinationPath = text.trim()
                        root.applyConfiguration()
                    }
                }

                VoButton {
                    text: root.t("Browse…", "انتخاب…")
                    onClicked: backupFolderDialog.open()
                }
            }
        }

        // Status line
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(40, statusText.implicitHeight + 20)
            radius: 10
            color: "#080c12"
            border.color: "#172533"

            Text {
                id: statusText
                anchors.fill: parent
                anchors.margins: 10
                text: root.t("Status: Ready for backup monitoring...", "وضعیت: آماده برای پایش و پشتیبان‌گیری...")
                color: "#8fb4c4"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
        }

        // Manual actions
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            VoButton {
                Layout.fillWidth: true
                primary: true
                text: root.t("Create Backup Now", "ایجاد بکاپ الان")
                onClicked: {
                    if (!root.requirePaths())
                        return
                    root.applyConfiguration()
                    root.setStatus("info", root.t("Status: Creating backup...", "وضعیت: در حال ایجاد بکاپ..."))
                    saveBackupManager.createBackup(root.saveDirPath, root.backupDestinationPath)
                }
            }

            VoButton {
                Layout.fillWidth: true
                text: root.t("Restore Latest Backup", "بازگردانی آخرین بکاپ")
                onClicked: {
                    if (!root.requirePaths())
                        return

                    var latest = saveBackupManager.latestBackupPath(root.backupDestinationPath)
                    if (!latest || latest.length === 0) {
                        root.setStatus("error", root.t("Status: No backups found", "وضعیت: هیچ بکاپی یافت نشد"))
                        return
                    }

                    root.pendingRestorePath = latest
                    restoreConfirm.openDialog(
                        root.t("Restore this backup?", "این بکاپ بازگردانی شود؟"),
                        root.t("Your current save files in\n%1\nwill be overwritten with:\n%2",
                               "فایل‌های سیو فعلی شما در\n%1\nبا این بکاپ جایگزین می‌شوند:\n%2")
                            .arg(root.saveDirPath).arg(latest),
                        root.t("Restore", "بازگردانی"), true)
                }
            }
        }
    }

    // ------------------------------------------------- inline components --

    component VoButton: Button {
        id: vb
        property bool primary: false
        hoverEnabled: true
        implicitHeight: 40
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

    component VoField: TextField {
        id: vf
        implicitHeight: 40
        leftPadding: 12
        rightPadding: 12
        color: "#eaf2f8"
        placeholderTextColor: "#506277"
        selectionColor: "#00e5ff55"
        selectedTextColor: "#ffffff"
        selectByMouse: true
        font.pixelSize: 12
        verticalAlignment: TextInput.AlignVCenter
        background: Rectangle {
            radius: 11
            color: "#080c12"
            border.color: vf.activeFocus ? "#00e5ff88" : "#1b2735"
        }
    }
}
