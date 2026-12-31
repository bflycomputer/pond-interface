import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Notifications
import ".." as Shell

// Collapsed-sidebar arrival surface. The card tracks the animated
// sidebar edge, so it never temporarily overlaps and then jumps with the
// compositor's work-area change.
PanelWindow {
  id: root

  required property var bar

  readonly property string outputName: bar && bar.screen ? bar.screen.name : ""
  readonly property bool outputMatches: Notifications.State.transientOutputName === ""
      || Notifications.State.transientOutputName === outputName
  readonly property bool requested: outputMatches
      && Notifications.State.transientVisible
      && bar.toastsFloating
  property real reveal: requested ? 1 : 0
  property var displayedNotification: ({})
  readonly property real cardHeight: toastCard.implicitHeight
  // Leave room for the panel shadow without moving the card on screen.
  readonly property int shadowPadding: 55

  screen: bar.screen
  visible: requested || reveal > 0.001
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? toastBlur : null
  onRevealChanged: toastBlur.changed()
  Region {
    id: toastBlur
    item: root.requested && root.reveal > Shell.PanelStyle.blurRevealOpacity ? toastCard.surface : null
    radius: toastCard.surface.radius
  }
  // The surface stays flush with the sidebar's edge and is large enough for
  // the widest bar; only the card moves when the bar slides or collapses.
  readonly property real insetX: Notifications.Style.desktopMargin
      + (Shell.Placement.horizontal ? bar.toastShift : bar.visibleInset)
  readonly property real insetY: Notifications.Style.desktopMargin
      + (Shell.Placement.horizontal ? bar.visibleInset : 0)
  implicitWidth: Notifications.Style.desktopMargin + Notifications.Style.interactiveWidth + shadowPadding
      + (Shell.Placement.horizontal ? bar.toastShift
          : Shell.Theme.sidebarOuterMargin + Shell.Theme.sidebarCardExpandedWidth)
  implicitHeight: cardHeight + Notifications.Style.desktopMargin + shadowPadding
      + (Shell.Placement.horizontal ? Shell.Placement.reserved : 0)
  mask: Region { item: toastCard }

  anchors {
    left: Shell.Placement.position === "left"
    right: Shell.Placement.position !== "left"
    top: !Shell.Placement.atBottom
    bottom: Shell.Placement.atBottom
  }

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-notification-toast-"
      + (outputName || "unknown")
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  Behavior on reveal { Shell.Motion { duration: Notifications.Style.panelDuration } }

  Component.onCompleted: {
    if (Notifications.State.currentTransient)
      displayedNotification = Notifications.State.currentTransient;
  }

  Connections {
    target: Notifications.State
    function onCurrentTransientChanged() {
      if (Notifications.State.currentTransient)
        root.displayedNotification = Notifications.State.currentTransient;
    }
  }

  Notifications.Card {
    id: toastCard
    onXChanged: toastBlur.changed()
    onYChanged: toastBlur.changed()
    x: Math.round(Shell.Placement.position === "left" ? root.insetX - (1 - root.reveal) * 4
        : root.width - root.insetX - Notifications.Style.panelWidth + (1 - root.reveal) * 4)
    y: Math.round(Shell.Placement.atBottom ? root.height - root.insetY - height : root.insetY)
    width: Notifications.Style.interactiveWidth
    height: implicitHeight
    opacity: root.reveal
    notification: root.displayedNotification
    onActivated: Notifications.State.activate(root.displayedNotification)
    onDismissed: Notifications.State.remove(root.displayedNotification)

    Shell.Shadow {
      anchors.fill: toastCard.surface
      cornerRadius: toastCard.surface.radius
      shadows: Shell.PanelStyle.frontShadows
      z: -1
    }
  }
}
