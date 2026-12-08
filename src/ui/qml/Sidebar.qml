import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#0a0f16"
    clip: true

    property bool compact: false
    property string currentPage: "home"
    property string profileName: qsTr("Local player")
    property string profileStatus: qsTr("Offline mode")
    signal pageChanged(string page)

    readonly property string profileInitials: {
        var parts = profileName.trim().split(/\s+/)
        var out = ""
        for (var i = 0; i < parts.length && out.length < 2; ++i)
            if (parts[i].length > 0)
                out += parts[i].charAt(0).toUpperCase()
        return out.length > 0 ? out : "?"
    }

    readonly property string iconBase: "qrc:/qt/qml/VoidOne.App/assets/icons/"

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 18
        anchors.bottomMargin: 16
        spacing: 14

        // ---- brand ----
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.compact ? 19 : 20
            Layout.rightMargin: root.compact ? 19 : 16
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 12
                color: "#00e5ff12"
                border.color: "#00e5ff38"

                Text {
                    anchors.centerIn: parent
                    text: "V"
                    color: "#00e5ff"
                    font.pixelSize: 18
                    font.bold: true
                }
            }

            ColumnLayout {
                visible: !root.compact
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: "VOIDONE"
                    color: "#eef5fa"
                    font.pixelSize: 14
                    font.bold: true
                    font.letterSpacing: 1.4
                }
                Text {
                    text: qsTr("PLAYER PLATFORM")
                    color: "#506477"
                    font.pixelSize: 8
                    font.bold: true
                    font.letterSpacing: 1.2
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.preferredHeight: 1
            color: "#162432"
        }

        // ---- navigation ----
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            SidebarButton {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                compact: root.compact
                iconSource: root.iconBase + "home.svg"
                voLabel: qsTr("Home")
                voSelected: root.currentPage === "home"
                onClicked: root.pageChanged("home")
            }

            SidebarButton {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                compact: root.compact
                iconSource: root.iconBase + "library.svg"
                voLabel: qsTr("Library")
                voSelected: root.currentPage === "library"
                onClicked: root.pageChanged("library")
            }

            SidebarButton {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                compact: root.compact
                iconSource: root.iconBase + "activity.svg"
                voLabel: qsTr("Activity")
                voSelected: root.currentPage === "activity"
                onClicked: root.pageChanged("activity")
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.preferredHeight: 1
            color: "#162432"
        }

        SidebarButton {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            compact: root.compact
            iconSource: root.iconBase + "settings.svg"
            voLabel: qsTr("Settings")
            voSelected: root.currentPage === "settings"
            onClicked: root.pageChanged("settings")
        }

        // ---- profile ----
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.preferredHeight: root.compact ? 52 : 66
            radius: 13
            color: "#0d151e"
            border.color: "#172635"

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.compact ? 8 : 11
                spacing: 9

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: 16
                    color: "#00e5ff12"
                    Text {
                        anchors.centerIn: parent
                        text: root.profileInitials
                        color: "#00e5ff"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                ColumnLayout {
                    visible: !root.compact
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: root.profileName
                        color: "#d9e4ec"
                        font.pixelSize: 10
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.profileStatus
                        color: "#4e6578"
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
