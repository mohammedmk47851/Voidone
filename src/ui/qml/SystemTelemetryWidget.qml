import QtQuick
import QtQuick.Layouts

// Two-value telemetry strip. Feed it real numbers from C++, e.g.
//   SystemTelemetryWidget { ramText: telemetry.ramUsage; cpuText: telemetry.cpuLoad }
// Until a value is provided it shows an em dash instead of fake data.
Rectangle {
    id: widget

    property string ramLabel: qsTr("RAM USAGE")
    property string cpuLabel: qsTr("CPU LOAD")
    property string ramText: ""
    property string cpuText: ""

    implicitWidth: 240
    implicitHeight: 48
    radius: 10
    color: "#0c141c"
    border.width: 1
    border.color: "#172533"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 18

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Text {
                text: widget.ramLabel
                color: "#64748b"
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.8
            }
            Text {
                Layout.fillWidth: true
                text: widget.ramText.length > 0 ? widget.ramText : "—"
                color: "#f8fafc"
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Text {
                text: widget.cpuLabel
                color: "#64748b"
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.8
            }
            Text {
                Layout.fillWidth: true
                text: widget.cpuText.length > 0 ? widget.cpuText : "—"
                color: "#00e5ff"
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }
        }
    }
}
