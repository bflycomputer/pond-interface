import QtQuick
import "../.." as Shell

Rectangle {
  id: root
  property bool accented: false
  readonly property bool highlighted: mouse.containsMouse || activeFocus
  property color ink: accented || highlighted ? Shell.PanelStyle.accentText : Shell.Theme.colors.text
  Behavior on ink { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
  signal clicked
  activeFocusOnTab: true
  Accessible.role: Accessible.Button
  Accessible.onPressAction: clicked()
  Keys.onReturnPressed: clicked()
  Keys.onSpacePressed: clicked()

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.accented && root.highlighted ? "#D8B8FA" : Shell.PanelStyle.accent
    opacity: root.accented || root.highlighted ? 1 : 0
    Behavior on opacity { Shell.HoverAnimation {} }
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
