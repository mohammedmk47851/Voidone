import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Compact play/pause pill. It does not play audio by itself: bind
// `trackTitle` / `isPlaying` to your player and react to `playToggled`.
Rectangle {
    id: musicWidget

    implicitWidth: 180
    implicitHeight: 38
    radius: height / 2
    color: "#0c141c"
    border.width: 1
    border.color: isPlaying ? "#00e5ff66" : "#172533"

    property bool isPlaying: false
    property string trackTitle: ""

    signal playToggled(bool playing)

    Behavior on border.color { ColorAnimation { duration: 140 } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 14
        spacing: 9

        Button {
            id: playBtn
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            Layout.alignment: Qt.AlignVCenter
            hoverEnabled: true
            Accessible.name: musicWidget.isPlaying ? qsTr("Pause") : qsTr("Play")

            background: Rectangle {
                radius: 13
                color: playBtn.down ? "#00e5ff30" : (playBtn.hovered ? "#00e5ff24" : "#00e5ff14")
            }
            contentItem: Text {
                text: musicWidget.isPlaying ? "⏸" : "▶"
                color: "#00e5ff"
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: {
                musicWidget.isPlaying = !musicWidget.isPlaying
                musicWidget.playToggled(musicWidget.isPlaying)
            }
        }

        Text {
            Layout.fillWidth: true
            text: musicWidget.trackTitle.length > 0
                  ? musicWidget.trackTitle
                  : (musicWidget.isPlaying ? qsTr("Playing") : qsTr("Paused"))
            color: musicWidget.isPlaying ? "#f8fafc" : "#74889c"
            font.pixelSize: 10
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
    }
}
