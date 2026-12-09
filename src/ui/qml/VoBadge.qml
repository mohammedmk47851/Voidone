import QtQuick

/*
  Small state label: platform, "Hidden", "Latest", and similar.
  tone: neutral | accent | success | warning | danger
*/
Rectangle {
    id: badge

    property string text: ""
    property string tone: "neutral"

    implicitWidth: label.implicitWidth + Theme.space.md
    implicitHeight: 22
    radius: Theme.radius.pill
    color: {
        if (tone === "accent") return Theme.color.accentSoft
        if (tone === "success") return Theme.color.successSoft
        if (tone === "warning") return Theme.color.warningSoft
        if (tone === "danger") return Theme.color.dangerSoft
        return Theme.color.raised
    }
    border.width: 1
    border.color: {
        if (tone === "accent") return Theme.color.accent
        if (tone === "success") return Theme.color.success
        if (tone === "warning") return Theme.color.warning
        if (tone === "danger") return Theme.color.danger
        return Theme.color.borderSubtle
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: badge.text
        font.family: Theme.type.family
        font.pixelSize: Theme.type.micro
        font.weight: Theme.type.weightSemibold
        color: {
            if (badge.tone === "accent") return Theme.color.accent
            if (badge.tone === "success") return Theme.color.success
            if (badge.tone === "warning") return Theme.color.warning
            if (badge.tone === "danger") return Theme.color.danger
            return Theme.color.textSecondary
        }
    }
}
