import QtQuick
import "../.." as Shell

Rectangle {
  id: root
  property int number
  width: 30; height: 30; radius: 15
  color: "#1affffff"
  Text {
    anchors.centerIn: parent
    text: root.number; color: Shell.Theme.colors.text
    font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
  }
}
