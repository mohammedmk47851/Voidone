import QtQuick
import QtQuick.Controls

/*
  Base dropdown surface. Menus are declared with VoMenuItem children.
*/
Menu {
    id: menu

    width: 200
    padding: Theme.space.xs

    background: Rectangle {
        color: Theme.color.raised
        radius: Theme.radius.sm
        border.width: 1
        border.color: Theme.color.borderSubtle
    }
}
