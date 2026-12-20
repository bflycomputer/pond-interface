pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Battery
import ".." as Shell

PanelWindow {
  id: root
  required property var bar

  screen: bar.screen
  visible: bar.popup === "battery"
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? card.blurRegion : null
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-battery-" + (screen ? screen.name : "unknown")
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  mask: Region {
    intersection: Intersection.Subtract
    regions: [root.bar.screenMask]
  }

  onVisibleChanged: if (visible) card.forceActiveFocus();

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onClicked: root.bar.popup = ""
  }

  Shell.Shadow {
    anchors.fill: card
    cornerRadius: card.radius
    shadows: Shell.PanelStyle.frontShadows
  }

  Battery.Card {
    id: card
    x: root.bar.popupX(width, 0)
    y: root.bar.popupY(height, 0)
    Keys.onEscapePressed: root.bar.popup = ""
  }
}
