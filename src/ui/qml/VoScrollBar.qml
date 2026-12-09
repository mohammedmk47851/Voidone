import QtQuick
import QtQuick.Controls

/*
  Thin scrollbar that fades out when idle. Use as:
    ScrollBar.vertical: VoScrollBar { }
*/
ScrollBar {
    id: bar

    width: 10
    policy: ScrollBar.AsNeeded
    minimumSize: 0.08

    contentItem: Rectangle {
        implicitWidth: 6
        implicitHeight: 6
        radius: 3
        color: bar.pressed ? Theme.color.borderStrong : Theme.color.borderSubtle
        opacity: bar.active ? 1.0 : 0.35

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion.fast }
        }
    }

    background: Item {}
}
