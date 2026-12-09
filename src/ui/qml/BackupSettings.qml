pragma Singleton

import QtQuick
import QtCore

/*
  Persisted save-protection configuration.

  One instance for the whole app so Home and the Save protection page cannot
  disagree about which folder is configured. Folder and auto-save keys keep the
  names used by the previous backup view, so those choices survive the rewrite.
  The interval uses a new key: the old UI stored seconds under "interval", and
  reinterpreting that number as minutes would silently change user behaviour.
*/
QtObject {
    id: settings

    Settings {
        id: store
        category: "SaveBackup"
        property string saveDir: ""
        property string backupDir: ""
        property int intervalMinutes: 30
        property bool autoSave: false
        property int maxBackups: 20
    }

    readonly property string saveDir: store.saveDir
    readonly property string backupDir: store.backupDir
    readonly property int intervalMinutes: store.intervalMinutes
    readonly property bool autoSave: store.autoSave
    readonly property int maxBackups: store.maxBackups
    readonly property bool configured: store.saveDir !== "" && store.backupDir !== ""

    function setSaveDir(value) { store.saveDir = String(value) }
    function setBackupDir(value) { store.backupDir = String(value) }
    function setIntervalMinutes(value) { store.intervalMinutes = Math.max(1, Number(value)) }
    function setAutoSave(value) { store.autoSave = Boolean(value) }
    function setMaxBackups(value) { store.maxBackups = Math.max(1, Number(value)) }
}
