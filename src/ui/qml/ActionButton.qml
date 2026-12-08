import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: control

    property string title: ""
    property string subtitle: ""
    property url iconSource: ""

    implicitHeight: 76
    padding: 13
    hoverEnabled: true
    Accessible.name: title

    background: Rectangle {
        radius: 14
        color: !control.enabled ? "#0a1018"
             : control.down ? "#101d29"
             : (control.hovered ? "#0f1923" : "#0a1018")
        border.width: 1
        border.color: control.visualFocus || (control.hovered && control.enabled) ? "#00e5ff66" : "#182635"
        opacity: control.enabled ? 1 : 0.5

        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
    }

    contentItem: RowLayout {
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            Layout.alignment: Qt.AlignVCenter
            radius: 11
            color: "#00e5ff10"

            Image {
                anchors.centerIn: parent
                width: 20
                height: 20
                source: control.iconSource
                sourceSize: Qt.size(40, 40)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 3

            Text {
                Layout.fillWidth: true
                text: control.title
                color: "#e9f2f8"
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: control.subtitle
                color: "#60748a"
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: "›"
            color: control.hovered ? "#00e5ff" : "#405365"
            font.pixelSize: 20
        }
    }
}
