import QtQuick

/*
  Single icon entry point. All SVG paths live here so a resource-prefix change
  is a one-line edit instead of a scavenger hunt across every view.
*/
Item {
    id: icon

    property string name: ""
    property int iconSize: Theme.size.iconMd

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        anchors.fill: parent
        source: icon.name === ""
                ? ""
                : "qrc:/qt/qml/VoidOne.App/assets/ui/icons/" + icon.name + ".svg"
        sourceSize.width: icon.iconSize * 2
        sourceSize.height: icon.iconSize * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: false
        cache: true
        visible: source !== "" && status !== Image.Error
    }
}
