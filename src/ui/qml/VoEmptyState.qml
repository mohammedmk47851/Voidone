import QtQuick

/*
  One icon, one sentence, one action. Used for every empty and no-result state.
*/
Column {
    id: state

    property string iconName: ""
    property string title: ""
    property string body: ""

    default property alias actions: actionsRow.data

    width: 420
    spacing: Theme.space.md

    Item {
        width: state.width
        height: 44

        VoIcon {
            anchors.centerIn: parent
            name: state.iconName
            iconSize: 40
            opacity: 0.45
        }
    }

    Text {
        width: state.width
        text: state.title
        font.family: Theme.type.family
        font.pixelSize: Theme.type.title
        font.weight: Theme.type.weightSemibold
        color: Theme.color.textPrimary
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

    Text {
        width: state.width
        text: state.body
        font.family: Theme.type.family
        font.pixelSize: Theme.type.body
        color: Theme.color.textSecondary
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        lineHeight: Theme.type.lineBody
    }

    Item {
        width: state.width
        height: actionsRow.height

        Row {
            id: actionsRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space.sm
        }
    }
}
