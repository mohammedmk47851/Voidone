import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/*
  Settings: language, storage locations, diagnostics and the facts the app can
  honestly report about itself. There is one theme, so Appearance is a statement
  rather than a fake control.
*/
Item {
    id: page

    signal openSavesRequested()
    signal notify(string message, string kind)

    readonly property bool hasInfo: typeof appInfo !== "undefined" && appInfo !== null
    readonly property string dataDir: hasInfo ? String(appInfo.dataDir || "") : ""
    readonly property string databaseFile: hasInfo ? String(appInfo.databaseFile || "") : ""
    readonly property string logFile: hasInfo ? String(appInfo.logFile || "") : ""
    readonly property string version: hasInfo ? String(appInfo.version || "") : ""
    readonly property string qtVersion: hasInfo ? String(appInfo.qtVersion || "") : ""
    readonly property bool protectionConfigured: BackupSettings.configured

    function infoValue(key) {
        return page.hasInfo ? String(appInfo[key] || "") : ""
    }

    function copyDiagnostics() {
        var lines = [
            "VoidOne " + infoValue("version"),
            "Qt " + infoValue("qtVersion"),
            "Language " + Locale.language,
            "Data " + infoValue("dataDir"),
            "Database " + infoValue("databaseFile"),
            "Log " + infoValue("logFile"),
            "Save folder " + (BackupSettings.saveDir !== "" ? BackupSettings.saveDir : "(not set)"),
            "Backup destination " + (BackupSettings.backupDir !== "" ? BackupSettings.backupDir : "(not set)")
        ]
        diagnostics.text = lines.join("\n")
        diagnostics.selectAll()
        diagnostics.copy()
        page.notify(Locale.t("settings.copied"), "success")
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
            width: Math.min(flick.width - Theme.space.xxl * 2, 880)
            spacing: Theme.space.lg

            Column {
                width: parent.width
                spacing: Theme.space.xs

                Text {
                    width: parent.width
                    text: Locale.t("settings.title")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.display
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                Text {
                    width: parent.width
                    text: Locale.t("settings.subtitle")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }
            }

            // -------------------------------------------------------- language
            VoSection {
                width: parent.width
                title: Locale.t("settings.language")
                description: Locale.t("settings.languageHelp")

                Row {
                    spacing: Theme.space.sm

                    VoChip {
                        text: Locale.t("settings.english")
                        selected: Locale.language === "en"
                        onClicked: Locale.setLanguage("en")
                    }

                    VoChip {
                        text: Locale.t("settings.persian")
                        selected: Locale.language === "fa"
                        onClicked: Locale.setLanguage("fa")
                    }
                }

                Text {
                    width: parent.width
                    text: Locale.t("settings.resetHint")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textTertiary
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }
            }

            // ------------------------------------------------------ appearance
            VoSection {
                width: parent.width
                title: Locale.t("settings.appearance")

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.md

                    Rectangle {
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        radius: Theme.radius.sm
                        color: Theme.color.bg
                        border.width: 1
                        border.color: Theme.color.borderSubtle

                        Rectangle {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            radius: 9
                            color: Theme.color.accent
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: Theme.space.xxs

                        Text {
                            width: parent.width
                            text: "Quiet Console"
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.body
                            font.weight: Theme.type.weightSemibold
                            color: Theme.color.textPrimary
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }

                        Text {
                            width: parent.width
                            text: Locale.t("settings.appearanceHelp")
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textSecondary
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                        }
                    }
                }
            }

            // ------------------------------------------------------- protection
            VoSection {
                width: parent.width
                title: Locale.t("settings.protection")
                description: Locale.t("settings.protectionHelp")

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("saves.statusLabel")
                    value: page.protectionConfigured
                           ? Locale.t("saves.configured")
                           : Locale.t("saves.notConfigured")
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Item { Layout.fillWidth: true }

                    VoButton {
                        text: Locale.t("settings.openSaves")
                        onClicked: page.openSavesRequested()
                    }
                }
            }

            // ---------------------------------------------------------- storage
            VoSection {
                width: parent.width
                title: Locale.t("settings.storage")

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("settings.dataFolder")
                    value: page.dataDir

                    VoIconButton {
                        iconName: "folder-open"
                        tooltip: Locale.t("settings.openData")
                        enabled: page.dataDir !== ""
                        onClicked: {
                            if (!VoUtil.openFolder(page.dataDir))
                                page.notify(Locale.t("saves.openFailed"), "error")
                        }
                    }
                }

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("settings.database")
                    value: page.databaseFile
                }

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("settings.logFile")
                    value: page.logFile

                    VoIconButton {
                        iconName: "folder-open"
                        tooltip: Locale.t("settings.openLogs")
                        enabled: page.logFile !== ""
                        onClicked: {
                            if (!VoUtil.openFolder(VoUtil.dirName(page.logFile)))
                                page.notify(Locale.t("saves.openFailed"), "error")
                        }
                    }
                }
            }

            // ------------------------------------------------------ diagnostics
            VoSection {
                width: parent.width
                title: Locale.t("settings.diagnostics")

                Text {
                    width: parent.width
                    text: Locale.t("settings.aboutBody")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textSecondary
                    horizontalAlignment: Locale.rtl ? Text.AlignRight : Text.AlignLeft
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Item { Layout.fillWidth: true }

                    VoButton {
                        iconName: "file"
                        text: Locale.t("settings.copyDiagnostics")
                        onClicked: page.copyDiagnostics()
                    }
                }
            }

            // ------------------------------------------------------------- about
            VoSection {
                width: parent.width
                title: Locale.t("settings.about")
                description: Locale.t("settings.aboutBody")

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("settings.version")
                    value: page.version
                }

                VoInfoRow {
                    width: parent.width
                    label: Locale.t("settings.qtVersion")
                    value: page.qtVersion
                }
            }
        }
    }

    // Clipboard bridge: QML has no direct clipboard API, so the diagnostics text
    // is written into an offscreen TextEdit and copied through the control.
    TextEdit {
        id: diagnostics
        visible: false
        width: 1
        height: 1
        readOnly: true
        selectByMouse: false
        text: ""
    }
}
