import QtQuick

/*
  Game artwork with an intentional fallback.

  There is no artwork pipeline yet, so a deterministic tinted monogram is the
  real design, not a broken image. When iconPath is populated later, the image
  replaces the monogram automatically.
*/
Item {
    id: art

    property string name: ""
    property string iconPath: ""
    property int cornerRadius: Theme.radius.md
    property real monogramScale: 0.34

    Rectangle {
        anchors.fill: parent
        radius: art.cornerRadius
        color: VoUtil.toneFor(art.name)
        border.width: 1
        border.color: Theme.color.borderSubtle
        clip: true

        Text {
            anchors.centerIn: parent
            text: VoUtil.monogram(art.name)
            visible: artwork.status !== Image.Ready
            font.family: Theme.type.family
            font.pixelSize: Math.max(Theme.type.caption, Math.round(Math.min(art.width, art.height) * art.monogramScale))
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textPrimary
            opacity: 0.9
        }

        Image {
            id: artwork
            anchors.fill: parent
            source: VoUtil.iconUrl(art.iconPath)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: source !== "" && status === Image.Ready
        }
    }
}
