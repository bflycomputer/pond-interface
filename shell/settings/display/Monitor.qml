import QtQuick
import "../.." as Shell
Rectangle {
  id: root
  property string title
  property string label
  property bool selected: false
  property bool arranging: false
  property bool dragging: false
  property bool hovered: false
  radius: 12
  color: selected ? Qt.alpha("#cba6f7", 0.07) : dragging ? "#3f3847" : hovered || activeFocus ? (arranging ? "#525252" : Shell.PanelStyle.controlHover) : arranging ? "#303030" : Shell.Theme.colors.monitorFill
  border.width: selected || dragging ? 1 : 0
  border.color: "#cba6f7"
  Column {
    anchors.centerIn: parent
    width: parent.width - 16
    Text {
      width: parent.width; height: 19
      visible: !!root.title
      text: root.title
      color: root.selected || root.dragging ? "#cba6f7" : "white"
      font.family: Shell.Theme.fontFamily
      font.pixelSize: 13; font.weight: Font.Medium
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
    }
    Text {
      width: parent.width
      text: root.label
      color: root.selected || root.dragging ? "#cba6f7" : Qt.rgba(1, 1, 1, 0.7)
      font.family: Shell.Theme.fontFamily
      font.pixelSize: 13; font.weight: Font.Medium
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap; maximumLineCount: root.title ? 1 : 2; elide: Text.ElideRight
    }
  }
}
