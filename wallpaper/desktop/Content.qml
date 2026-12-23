import QtQuick
import Pond.Daylight

Rectangle {
  id: root
  property bool custom: false
  property bool dimmed: false
  property url imageSource: ""
  property alias now: sky.now
  property alias live: sky.live
  color: "#0b101c"
  layer.enabled: root.dimmed && !root.custom
  layer.format: ShaderEffectSource.RGBA16F

  Sky {
    id: sky
    anchors.fill: parent
    visible: !root.custom
  }
  Image {
    id: photo
    objectName: "wallpaperImage"
    anchors.fill: parent
    visible: !root.dimmed
    source: root.custom ? root.imageSource : ""
    sourceSize: Qt.size(Math.ceil(width * sky.pixelRatio), Math.ceil(height * sky.pixelRatio))
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
  }
  // Dither the scrim over custom wallpapers; the sky already includes noise.
  ShaderEffect {
    anchors.fill: parent
    visible: root.custom && root.dimmed && photo.status === Image.Ready
    property Image source: photo
    property size crop: Qt.size(width / photo.paintedWidth, height / photo.paintedHeight)
    property size pixels: Qt.size(photo.implicitWidth, photo.implicitHeight)
    fragmentShader: Qt.resolvedUrl("dither.frag.qsb")
  }
  Rectangle {
    visible: root.dimmed && !root.custom
    width: parent.width * 788 / 1728
    height: parent.height
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.4) }
      GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0) }
    }
  }
}
