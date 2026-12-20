pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Apps
import ".." as Shell

// Searchable app list for pinning and unpinning, opened from the pinned pill.
PanelWindow {
  id: root
  required property var bar

  screen: bar.screen
  visible: bar.popup === "apps"
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? card.blurRegion : null
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-settings-apps-" + (screen ? screen.name : "unknown")
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  mask: Region {
    intersection: Intersection.Subtract
    regions: [root.bar.screenMask]
  }

  onVisibleChanged: if (visible) card.reset()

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

  Apps.AppPicker {
    id: card
    x: root.bar.popupX(width, root.bar.pinnedCenterX)
    y: root.bar.popupY(height, root.bar.pinnedCenterY)
    height: Math.min(460, root.height - 90)
    placeholder: "Pin an app"
    chosenIds: Apps.State.pinnedIds
    onToggled: id => Apps.State.toggle(id)
    onClosed: root.bar.popup = ""
  }
}
