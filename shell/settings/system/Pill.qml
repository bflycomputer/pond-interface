import QtQuick
import "../.." as Shell

Rectangle {
  id: pill
  property string text
  property bool primary: false
  signal clicked
  height: 48; radius: 24
  color: primary ? Shell.PanelStyle.accent : Shell.PanelStyle.controlFill
  Accessible.role: Accessible.Button
  Accessible.name: text
  Accessible.onPressAction: clicked()
  Text {
    anchors.centerIn: parent
    text: pill.text; color: pill.primary ? Shell.PanelStyle.accentText : Shell.Theme.colors.text
    font.family: Shell.Theme.fontFamily; font.weight: Font.Medium; font.pixelSize: 15
  }
  HoverHandler { cursorShape: Qt.PointingHandCursor }
  TapHandler { onTapped: pill.clicked() }
}
