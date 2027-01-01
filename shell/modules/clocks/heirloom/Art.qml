import QtQuick
import QtQuick.Effects

Item {
  id: root
  required property string source
  required property color ink
  width: 156; height: 156

  Image {
    id: image
    anchors.fill: parent
    visible: false
    source: root.source
    sourceSize: Qt.size(root.width * 2, root.height * 2)
    mipmap: true
  }
  MultiEffect {
    anchors.fill: parent
    source: image
    colorization: 1; colorizationColor: root.ink
  }
}
