pragma Singleton

import QtQuick

/*
  Small shared helpers. Keeping them in one place stops pages from growing
  their own copy of path, date and size formatting.
*/
QtObject {
    id: util

    // QUrl (folder dialog) -> plain local path.
    function toLocalPath(url) {
        var s = String(url)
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

    // Local file path -> file URL usable by Image.source.
    function iconUrl(path) {
        var p = String(path || "").trim()
        if (p === "")
            return ""
        p = p.replace(/\\/g, "/")
        if (p.indexOf("file:") === 0)
            return p
        if (p.charAt(0) !== "/")
            p = "/" + p
        return "file://" + p
    }

    function folderUrl(path) {
        var p = String(path || "").trim()
        if (p === "")
            return ""
        p = p.replace(/\\/g, "/")
        if (p.indexOf("file:") === 0)
            return p
        if (p.charAt(0) !== "/")
            p = "/" + p
        return "file://" + p
    }

    function openFolder(path) {
        var url = folderUrl(path)
        if (url === "")
            return false
        return Qt.openUrlExternally(url)
    }

    // Best-effort overlap check for user-facing validation. The backend repeats
    // the check on canonical paths, so this is a courtesy, not the guarantee.
    function overlap(first, second) {
        function clean(value) {
            return String(value || "")
                    .replace(/\\/g, "/")
                    .replace(/\/+$/, "")
                    .toLowerCase()
        }
        var a = clean(first)
        var b = clean(second)
        if (a === "" || b === "")
            return false
        return a === b || a.indexOf(b + "/") === 0 || b.indexOf(a + "/") === 0
    }

    function baseName(path) {
        var p = String(path || "").replace(/\\/g, "/")
        var index = p.lastIndexOf("/")
        return index >= 0 ? p.substring(index + 1) : p
    }

    function dirName(path) {
        var p = String(path || "").replace(/\\/g, "/")
        var index = p.lastIndexOf("/")
        return index > 0 ? p.substring(0, index) : p
    }

    function monogram(text) {
        var s = String(text || "").trim()
        if (s === "")
            return "?"
        return s.charAt(0).toUpperCase()
    }

    // Deterministic muted tone per game so placeholders stay distinguishable
    // without inventing artwork.
    function toneFor(text) {
        var hash = 0
        var s = String(text || "")
        for (var i = 0; i < s.length; ++i)
            hash = (hash * 31 + s.charCodeAt(i)) % 360
        return Qt.hsla(hash / 360, 0.28, 0.30, 1.0)
    }

    function formatBytes(bytes) {
        if (bytes === undefined || bytes === null || bytes < 0)
            return ""
        if (bytes < 1024)
            return VoLocale.num(bytes) + " B"
        var units = ["KB", "MB", "GB", "TB"]
        var value = bytes
        var index = -1
        do {
            value /= 1024
            ++index
        } while (value >= 1024 && index < units.length - 1)
        var rounded = value >= 10 ? value.toFixed(0) : value.toFixed(1)
        return VoLocale.num(rounded) + " " + units[index]
    }

    function dateTime(seconds) {
        if (!seconds || seconds <= 0)
            return VoLocale.t("common.never")
        return VoLocale.num(Qt.formatDateTime(new Date(seconds * 1000), "yyyy-MM-dd HH:mm"))
    }

    function dateOnly(seconds) {
        if (!seconds || seconds <= 0)
            return VoLocale.t("common.never")
        return VoLocale.num(Qt.formatDate(new Date(seconds * 1000), "yyyy-MM-dd"))
    }

    function relativeTime(seconds) {
        if (!seconds || seconds <= 0)
            return VoLocale.t("common.never")
        var diff = Math.floor(Date.now() / 1000) - seconds
        if (diff < 0)
            return VoLocale.t("time.justNow")
        if (diff < 60)
            return VoLocale.t("time.justNow")
        if (diff < 3600)
            return VoLocale.t("time.minutesAgo", VoLocale.num(Math.floor(diff / 60)))
        if (diff < 86400)
            return VoLocale.t("time.hoursAgo", VoLocale.num(Math.floor(diff / 3600)))
        var days = Math.floor(diff / 86400)
        if (days === 1)
            return VoLocale.t("time.yesterday")
        if (days < 7)
            return VoLocale.t("time.daysAgo", VoLocale.num(days))
        return dateOnly(seconds)
    }

    // "today" | "thisWeek" | "earlier"
    function groupFor(seconds) {
        if (!seconds || seconds <= 0)
            return "earlier"
        var now = new Date()
        var then = new Date(seconds * 1000)
        if (now.getFullYear() === then.getFullYear()
                && now.getMonth() === then.getMonth()
                && now.getDate() === then.getDate()) {
            return "today"
        }
        if (Math.floor(Date.now() / 1000) - seconds < 7 * 86400)
            return "thisWeek"
        return "earlier"
    }

    // Folder names look like autosave_2026-12-08_22-50-28-123.
    function backupDate(folderName) {
        var m = /(\d{4})-(\d{2})-(\d{2})_(\d{2})-(\d{2})-(\d{2})-(\d{3})/.exec(String(folderName || ""))
        if (!m)
            return null
        return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]),
                        Number(m[4]), Number(m[5]), Number(m[6]), Number(m[7]))
    }

    function shortPath(path, maxLength) {
        var s = String(path || "")
        var max = maxLength || 64
        if (s.length <= max)
            return s
        var keep = Math.floor((max - 1) / 2)
        return s.substring(0, keep) + "…" + s.substring(s.length - keep)
    }

    function pluralGames(count) {
        return VoLocale.t("library.count", VoLocale.num(count))
    }
}
