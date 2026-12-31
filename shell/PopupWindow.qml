import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Shell

PanelWindow {
  id: root
  required property var bar
  required property string name
  default property Item card

  screen: bar.screen
  visible: bar.popup === name
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? card.blurRegion : null
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-" + name + "-" + (screen ? screen.name : "unknown")
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  mask: Region {
    intersection: Intersection.Subtract
    regions: [root.bar.mask]
  }

  onVisibleChanged: if (visible) card.forceActiveFocus()

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onClicked: root.bar.popup = ""
  }
  Shell.Shadow {
    anchors.fill: holder
    cornerRadius: Shell.PanelStyle.radius
    shadows: Shell.PanelStyle.frontShadows
  }
  Item {
    id: holder
    x: Shell.Theme.sidebarOuterMargin + root.bar.cardWidth + 10
    y: Math.max(Shell.Theme.sidebarOuterMargin,
        Math.min(root.bar.popupY, root.height - height - Shell.Theme.sidebarOuterMargin))
    width: root.card.width; height: root.card.height
    children: [root.card]
    Keys.onEscapePressed: root.bar.popup = ""
  }
}
