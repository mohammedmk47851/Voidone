import QtQuick
import QtQuick.Controls

/*
  Shared context menu for every place a game can be acted on.

  Menu content is declared with VoMenuItem rather than relying on Menu.delegate,
  because the delegate only styles items generated from plain data.
*/
VoMenu {
    id: menu

    property string gameName: ""
    property bool favorite: false
    property bool hidden: false

    signal launchRequested()
    signal detailsRequested()
    signal favoriteToggled()
    signal hideRequested()
    signal unhideRequested()
    signal openFolderRequested()
    signal removeRequested()

    width: 224

    VoMenuItem {
        text: VoLocale.t("action.play")
        onTriggered: menu.launchRequested()
    }

    VoMenuItem {
        text: VoLocale.t("action.details")
        onTriggered: menu.detailsRequested()
    }

    MenuSeparator {
        contentItem: Rectangle {
            implicitHeight: 1
            implicitWidth: 180
            color: Theme.color.borderSubtle
        }
    }

    VoMenuItem {
        text: menu.favorite ? VoLocale.t("action.unfavorite") : VoLocale.t("action.favorite")
        onTriggered: menu.favoriteToggled()
    }

    VoMenuItem {
        text: menu.hidden ? VoLocale.t("action.unhide") : VoLocale.t("action.hide")
        onTriggered: {
            if (menu.hidden)
                menu.unhideRequested()
            else
                menu.hideRequested()
        }
    }

    VoMenuItem {
        text: VoLocale.t("action.openFolder")
        onTriggered: menu.openFolderRequested()
    }

    MenuSeparator {
        contentItem: Rectangle {
            implicitHeight: 1
            implicitWidth: 180
            color: Theme.color.borderSubtle
        }
    }

    VoMenuItem {
        text: VoLocale.t("action.remove")
        onTriggered: menu.removeRequested()
    }
}
