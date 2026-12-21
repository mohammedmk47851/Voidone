pragma Singleton

import QtCore

/*
  Persisted save-protection configuration.

  One instance for the whole app so Home and the Save protection page cannot
  disagree about which folder is configured. Folder and auto-save keys keep the
  names used by the previous backup view, so those choices survive the rewrite.
  The interval uses a new key: the old UI stored seconds under "interval", and
  reinterpreting that number as minutes would silently change user behaviour.
*/
Settings {
    id: settings
    category: "SaveBackup"

    property string saveDir: ""
    property string backupDir: ""
    property int intervalMinutes: 30
    property bool autoSave: false
    property int maxBackups: 20

    readonly property bool configured: saveDir !== "" && backupDir !== ""

    function setSaveDir(value) { saveDir = String(value) }
    function setBackupDir(value) { backupDir = String(value) }
    function setIntervalMinutes(value) { intervalMinutes = Math.max(1, Number(value)) }
    function setAutoSave(value) { autoSave = Boolean(value) }
    function setMaxBackups(value) { maxBackups = Math.max(1, Number(value)) }
}
