pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Desktop
import ".." as Shell

// Widgets between the wallpaper and the windows. Right-click to arrange them.
PanelWindow {
  id: root
  color: "transparent"
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Bottom
  WlrLayershell.namespace: "pond-desktop"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? blur : null
  Region { id: blur; regions: Array.from(layer.children).map(item => item.blurRegion).filter(Boolean) }
  Desktop.Metrics { id: metrics; width: root.width; height: root.height }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.RightButton
    onClicked: Desktop.State.edit(root.screen.name)
  }
  Item {
    id: layer
    anchors.fill: parent
    Repeater {
      model: Desktop.State.on(root.screen.name)
      delegate: Desktop.WidgetFrame {
        required property var modelData
        readonly property rect place: metrics.frame(modelData)
        widget: modelData
        x: place.x; y: place.y; width: place.width; height: place.height
      }
    }
  }
}
