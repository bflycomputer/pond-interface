import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "." as Battery
import ".." as Shell

PanelWindow {
  id: root
  required property var bar
  required property var above
  readonly property bool fullscreen: bar.fullscreenCovered

  screen: bar.screen
  visible: Battery.State.alert > 0 && (fullscreen || bar.toastsFloating)
  color: "transparent"
  // Away from fullscreen the surface stays flush with the sidebar's edge and
  // the card moves inside it as the bar slides in and out.
  readonly property real insetX: 20 + (Shell.Placement.horizontal ? bar.toastShift : bar.visibleInset)
  readonly property real insetY: 20 + (Shell.Placement.horizontal ? bar.visibleInset : 0)
      + (above.visible ? above.cardHeight : 0)
  implicitWidth: fullscreen ? card.width + 68 : Math.ceil(insetX) + card.width + 34
  implicitHeight: card.height + (fullscreen ? 54 : Math.ceil(insetY) + 131)
  mask: Region { item: card }

  anchors {
    left: root.fullscreen || Shell.Placement.position === "left"
    right: !root.fullscreen && Shell.Placement.position !== "left"
    top: !root.fullscreen && !Shell.Placement.atBottom
    bottom: root.fullscreen || Shell.Placement.atBottom
  }
  margins {
    left: fullscreen ? Math.round((screen.width - card.width) / 2) - 34 : 0
  }

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-battery-alert-" + (screen ? screen.name : "unknown")
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  Item {
    id: card
    x: root.fullscreen ? 34 : Shell.Placement.position === "left" ? root.insetX
        : root.width - root.insetX - width
    y: root.fullscreen ? 14 : Shell.Placement.atBottom ? root.height - root.insetY - height : root.insetY
    width: root.fullscreen ? Math.ceil(label.implicitWidth) + 46 : 140
    height: root.fullscreen ? 32 : 34

    Shell.Shadow {
      anchors.fill: parent
      cornerRadius: surface.radius
      shadows: Shell.PanelStyle.controlShadows
    }

    Rectangle {
      id: surface
      anchors.fill: parent
      radius: root.fullscreen ? 4 : 8
      color: Battery.State.lowSurface
    }

    FontMetrics { id: metrics; font: label.font }

    Text {
      id: label
      x: 12
      y: (parent.height - metrics.capitalHeight) / 2 + metrics.capitalHeight - baselineOffset
      text: "Battery at " + Battery.State.level + "%"
      color: Battery.State.lowColor
      font.family: Shell.Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 13
    }

    Rectangle {
      anchors.fill: dismiss
      radius: root.fullscreen ? 2 : 4
      color: dismiss.hovered ? Qt.alpha(Battery.State.lowColor, 0.1) : "transparent"
    }

    Shell.IconButton {
      id: dismiss
      x: parent.width - (root.fullscreen ? 28 : 29)
      y: (parent.height - 24) / 2
      iconSource: Qt.resolvedUrl("../assets/battery/dismiss.svg")
      iconWidth: 24
      iconHeight: 24
      restingOpacity: root.fullscreen ? 1 : 0.3
      animateGlyphOpacity: false
      layer.enabled: true
      layer.effect: MultiEffect { colorization: 1; colorizationColor: Battery.State.lowColor }
      onClicked: Battery.State.alert = 0
      Accessible.role: Accessible.Button
      Accessible.name: "Dismiss"
      Accessible.onPressAction: Battery.State.alert = 0
    }
  }
}
