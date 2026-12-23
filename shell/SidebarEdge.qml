import QtQuick
import Quickshell
import Quickshell.Wayland

// Over a fullscreen window the sidebar hides; hovering the bottom screen edge
// brings it out wherever it is placed. A bar at the bottom uses its own edge.
PanelWindow {
  id: root

  required property var bar

  screen: bar.screen
  visible: bar.fullscreenCovered && !Placement.atBottom
  onVisibleChanged: if (!visible) bar.bottomEdgeHovered = false
  color: "transparent"

  anchors {
    left: true
    right: true
    bottom: true
  }
  implicitHeight: bar.edgeStrip

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-sidebar-edge"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  HoverHandler {
    onHoveredChanged: {
      root.bar.bottomEdgeHovered = hovered;
      // Leave time to reach a bar on another edge.
      if (!hovered) root.bar.peek(1000);
    }
  }
}
