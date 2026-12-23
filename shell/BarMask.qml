import Quickshell

// Input area of the sidebar. The offsets translate it into screen coordinates
// for the full-screen surfaces that must leave the sidebar clickable.
Region {
  id: root
  required property var bar
  property real offsetX: 0
  property real offsetY: 0
  x: offsetX + bar.inputRect.x
  y: offsetY + bar.inputRect.y
  width: bar.inputRect.width
  height: bar.inputRect.height
  // Let the background receive clicks between the card stacks.
  Region {
    x: root.offsetX
    y: root.offsetY + root.bar.gapRect.y
    width: root.bar.gapRect.width
    height: root.bar.gapRect.height
    intersection: Intersection.Subtract
  }
  // The pinned apps sit inside that gap.
  Region {
    x: root.offsetX + root.bar.pinnedRect.x
    y: root.offsetY + root.bar.pinnedRect.y
    width: root.bar.pinnedRect.width
    height: root.bar.pinnedRect.height
  }
  // Region.item can retain the opening animation's scaled bounds and leave
  // the close button outside the input mask. Track the panel bounds directly.
  Region {
    x: root.offsetX + (root.bar.activePanel ? root.bar.activePanel.x : 0)
    y: root.offsetY + (root.bar.activePanel ? root.bar.activePanel.y : 0)
    width: root.bar.activePanel ? root.bar.activePanel.width : 0
    height: root.bar.activePanel ? root.bar.activePanel.height : 0
  }
}
