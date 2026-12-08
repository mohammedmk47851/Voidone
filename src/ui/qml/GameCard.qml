import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card

    required property int gameId
    required property string gameName
    required property string exePath
    required property string iconPath
    required property string platform
    required property int itemIndex
    property bool compact: false
    property bool favorite: false
    property int playCount: 0
    property string source: ""

    signal detailsRequested()
    signal launchRequested(string path)

    readonly property bool hot: hover.hovered || playButton.visualFocus

    // Accepts "file:///...", "qrc:/...", "C:\path\icon.png" or "/home/..".
    function iconUrl(p) {
        if (!p || p.length === 0)
            return ""
        if (/^[a-z][a-z0-9+.\-]+:/i.test(p))
            return p
        p = p.replace(/\\/g, "/")
        return p.charAt(0) === "/" ? "file://" + encodeURI(p) : "file:///" + encodeURI(p)
    }

    radius: 16
    color: hot ? "#111d29" : "#0c131b"
    border.width: 1
    border.color: hot ? "#00e5ff66" : "#172533"

    scale: hot ? 1.015 : 1.0
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    // Soft glow: a plain rectangle behind the card. A MultiEffect used as
    // layer.effect is clipped to the item's own bounds, so it never glowed.
    Rectangle {
        z: -1
        anchors.fill: parent
        anchors.margins: -3
        radius: card.radius + 3
        color: "transparent"
        border.width: 3
        border.color: "#00e5ff"
        opacity: card.hot ? 0.12 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: card.radius * 0.6
        anchors.rightMargin: card.radius * 0.6
        height: 2
        radius: 1
        color: card.hot ? "#00e5ff" : "#00e5ff20"
    }

    // HoverHandler is passive, so hovering the Play / ⋯ buttons does not
    // make the card flicker (a hover MouseArea gets shadowed by its children).
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton)
                card.launchRequested(card.exePath)
        }
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton)
                card.detailsRequested()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: card.compact ? 13 : 16
        spacing: card.compact ? 8 : 11

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: card.compact ? 34 : 40
                Layout.preferredHeight: Layout.preferredWidth
                radius: card.compact ? 9 : 11
                color: "#00e5ff10"
                border.color: "#00e5ff22"
                clip: true

                // Monogram fallback, replaced by the icon once it has loaded.
                Text {
                    anchors.centerIn: parent
                    visible: iconImage.status !== Image.Ready
                    text: card.gameName.length > 0 ? card.gameName.charAt(0).toUpperCase() : "?"
                    color: "#00e5ff"
                    font.pixelSize: card.compact ? 15 : 18
                    font.bold: true
                }

                Image {
                    id: iconImage
                    anchors.fill: parent
                    anchors.margins: 4
                    source: card.iconUrl(card.iconPath)
                    visible: status === Image.Ready
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(96, 96)
                    smooth: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: card.gameName
                    color: "#eaf2f7"
                    font.pixelSize: card.compact ? 13 : 15
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        var parts = []
                        if (card.platform.length > 0)
                            parts.push(card.platform)
                        if (card.playCount > 0)
                            parts.push(card.playCount + " " + qsTr("plays"))
                        return parts.join("  •  ")
                    }
                    color: "#506477"
                    font.pixelSize: 9
                    font.bold: true
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: card.favorite
                text: "★"
                color: "#00e5ff"
                font.pixelSize: 13
            }

            ToolButton {
                id: moreButton
                implicitWidth: 28
                implicitHeight: 28
                text: "⋯"
                onClicked: card.detailsRequested()
                ToolTip.visible: hovered
                ToolTip.delay: 600
                ToolTip.text: qsTr("Details & options")
                background: Rectangle {
                    radius: 8
                    color: moreButton.hovered ? "#16222e" : "transparent"
                }
                contentItem: Text {
                    text: moreButton.text
                    color: moreButton.hovered ? "#9db3c6" : "#53697c"
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            visible: !card.compact
            Layout.fillWidth: true
            text: card.exePath
            color: "#405467"
            font.pixelSize: 9
            elide: Text.ElideMiddle
        }

        Button {
            id: playButton
            Layout.fillWidth: true
            Layout.preferredHeight: card.compact ? 34 : 38
            hoverEnabled: true
            text: qsTr("Play")
            onClicked: card.launchRequested(card.exePath)

            background: Rectangle {
                radius: 9
                color: playButton.down ? "#00b8ce" : (playButton.hovered ? "#19eaff" : "#00d8ef")
                border.width: playButton.visualFocus ? 2 : 0
                border.color: "#ffffff"
            }

            contentItem: RowLayout {
                spacing: 7
                Item { Layout.fillWidth: true }
                Text {
                    text: "▶"
                    color: "#041015"
                    font.pixelSize: 10
                    font.bold: true
                }
                Text {
                    text: playButton.text
                    color: "#041015"
                    font.pixelSize: 11
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
            }
        }
    }
}
