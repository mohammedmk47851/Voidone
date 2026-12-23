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
        var notSet = VoLocale.t("settings.notSet")
        var lines = [
            "VoidOne " + infoValue("version"),
            "Qt " + infoValue("qtVersion"),
            VoLocale.t("settings.diagLanguage") + " " + VoLocale.language,
            VoLocale.t("settings.diagData") + " " + infoValue("dataDir"),
            VoLocale.t("settings.diagDatabase") + " " + infoValue("databaseFile"),
            VoLocale.t("settings.diagLog") + " " + infoValue("logFile"),
            VoLocale.t("settings.diagSaveFolder") + " "
                + (BackupSettings.saveDir !== "" ? BackupSettings.saveDir : notSet),
            VoLocale.t("settings.diagBackupDest") + " "
                + (BackupSettings.backupDir !== "" ? BackupSettings.backupDir : notSet)
        ]
        diagnostics.text = lines.join("\n")
        diagnostics.selectAll()
        diagnostics.copy()
        page.notify(VoLocale.t("settings.copied"), "success")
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
                    text: VoLocale.t("settings.title")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.display
                    font.weight: Theme.type.weightSemibold
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("settings.subtitle")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.body
                    color: Theme.color.textSecondary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            // -------------------------------------------------------- language
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.language")
                description: VoLocale.t("settings.languageHelp")

                Row {
                    spacing: Theme.space.sm

                    VoChip {
                        text: VoLocale.t("settings.english")
                        selected: VoLocale.language === "en"
                        onClicked: VoLocale.setLanguage("en")
                    }

                    VoChip {
                        text: VoLocale.t("settings.persian")
                        selected: VoLocale.language === "fa"
                        onClicked: VoLocale.setLanguage("fa")
                    }
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("settings.resetHint")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textTertiary
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignLeft
                }
            }

            // ------------------------------------------------------ appearance
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.appearance")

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
                            horizontalAlignment: Text.AlignLeft
                        }

                        Text {
                            width: parent.width
                            text: VoLocale.t("settings.appearanceHelp")
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textSecondary
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignLeft
                        }
                    }
                }
            }

            // ------------------------------------------------------- protection
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.protection")
                description: VoLocale.t("settings.protectionHelp")

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("saves.statusLabel")
                    value: page.protectionConfigured
                           ? VoLocale.t("saves.configured")
                           : VoLocale.t("saves.notConfigured")
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Item { Layout.fillWidth: true }

                    VoButton {
                        text: VoLocale.t("settings.openSaves")
                        onClicked: page.openSavesRequested()
                    }
                }
            }

            // ---------------------------------------------------------- storage
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.storage")

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("settings.dataFolder")
                    value: page.dataDir

                    VoIconButton {
                        iconName: "folder-open"
                        tooltip: VoLocale.t("settings.openData")
                        enabled: page.dataDir !== ""
                        onClicked: {
                            if (!VoUtil.openFolder(page.dataDir))
                                page.notify(VoLocale.t("saves.openFailed"), "error")
                        }
                    }
                }

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("settings.database")
                    value: page.databaseFile
                }

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("settings.logFile")
                    value: page.logFile

                    VoIconButton {
                        iconName: "folder-open"
                        tooltip: VoLocale.t("settings.openLogs")
                        enabled: page.logFile !== ""
                        onClicked: {
                            if (!VoUtil.openFolder(VoUtil.dirName(page.logFile)))
                                page.notify(VoLocale.t("saves.openFailed"), "error")
                        }
                    }
                }
            }

            // ------------------------------------------------------ diagnostics
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.diagnostics")

                Text {
                    width: parent.width
                    text: VoLocale.t("settings.diagnosticsBody")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textSecondary
                    horizontalAlignment: Text.AlignLeft
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.space.sm

                    Item { Layout.fillWidth: true }

                    VoButton {
                        iconName: "file"
                        text: VoLocale.t("settings.copyDiagnostics")
                        onClicked: page.copyDiagnostics()
                    }
                }
            }

            // ------------------------------------------------------------- about
            VoSection {
                width: parent.width
                title: VoLocale.t("settings.about")
                description: VoLocale.t("settings.aboutBody")

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("settings.version")
                    value: page.version
                }

                VoInfoRow {
                    width: parent.width
                    label: VoLocale.t("settings.qtVersion")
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
