import QtQuick
import qs as Shell

Column {
  id: root
  property string time
  property string period
  property color ink: "white"

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    height: 19; verticalAlignment: Text.AlignVCenter
    text: root.time
    color: root.ink
    font.family: Shell.Theme.fontFamily; font.pixelSize: 15; font.weight: 550; font.letterSpacing: -0.45
  }
  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    visible: !!text
    height: 13; verticalAlignment: Text.AlignVCenter
    text: root.period
    color: root.ink; opacity: 0.58
    font.family: Shell.Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium
  }
}
