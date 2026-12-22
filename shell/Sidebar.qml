import QtQuick
import Quickshell
import Quickshell.Wayland
import "apps" as Apps
import "audio" as Audio
import "bluetooth" as Bluetooth
import "settings" as Settings
import "vpn" as Vpn
import "wifi" as Wifi
import "calendar" as Calendar
import "media" as Media
import "minimap" as Minimap
import "notifications" as Notifications
import "installs" as Installs
import Pond.Screenshot as Screenshot

PanelWindow {
  id: root
  required property bool expanded
  property string popup: ""
  property real collapseProgress: expanded ? 0 : 1
  signal toggleRequested
  // Pointer hover, an open panel, or a short peek keeps an auto-hidden bar out.
  readonly property bool held: panelOpen || popup !== ""
      || (Notifications.State.panelOpen && Notifications.State.panelOutputName === screen?.name)
      || workspacesCard.dragSession.active || Screenshot.State.dragging
  // Over a fullscreen window the bar always hides, so it does not cover the window.
  readonly property bool hides: Placement.autohide || fullscreenCovered
  readonly property bool revealed: !hides || barHover.hovered || held || summoned || linger.running
      || (bottomEdgeHovered && fullscreenCovered)
  // Set by SidebarEdge: in fullscreen, hovering the bottom screen edge brings the bar out.
  property bool bottomEdgeHovered: false
  // Brought out by the keybind. Stays until pressed again or the pointer visits and leaves.
  property bool summoned: false
  property real reveal: revealed ? 1 : 0
  Behavior on reveal { Motion {} }
  onHeldChanged: if (!held) peek(400)
  onExpandedChanged: peek(1500)
  onRevealChanged: cardBlur.changed()
  function peek(duration) {
    linger.interval = duration;
    linger.restart();
  }
  Timer { id: linger; interval: 400 }
  HoverHandler { id: barHover; onHoveredChanged: if (!hovered) { root.summoned = false; root.peek(400); } }
  Connections {
    target: Placement
    function onPositionChanged() {
      root.dismissPanels();
      root.popup = "";
      Notifications.State.closePanel();
      root.peek(1500);
    }
    function onAutohideChanged() { root.summoned = false; root.peek(1500); }
    function onRevealRequested(outputName) {
      if (!root.hides || outputName !== root.screen.name) return;
      linger.stop();
      root.summoned = !root.summoned;
    }
  }
  Connections {
    target: Screenshot.State
    function onImageSourceChanged() {
      if (Screenshot.State.imageSource && Screenshot.State.outputName === root.screen.name) root.peek(3000);
    }
  }

  // Distance from the screen edge to the far side of the cards.
  readonly property real barInset: Theme.sidebarOuterMargin
      + (Placement.horizontal ? Placement.barHeight : cardWidth)
  readonly property real visibleInset: barInset * reveal
  readonly property real slide: (1 - reveal) * (barInset + Theme.sidebarFadeWidth)
  // Feedback that normally appears inside the expanded cards needs its own surface.
  readonly property bool floating: Placement.horizontal || !revealed
  readonly property bool toastsFloating: floating || collapseProgress > 0.42
  readonly property var activeControls: horizontalBar.item ? horizontalBar.item.controls : controls

  // Top and bottom open panels in the corner that toasts use; step aside.
  readonly property real toastShift: Placement.horizontal && activePanel ? activePanel.width + 10 : 0

  readonly property int edgeStrip: 3
  // In fullscreen only the bottom edge reveals the bar; SidebarEdge covers it
  // unless the bar itself sits there.
  readonly property real inputDepth: !revealed ? (fullscreenCovered && !Placement.atBottom ? 0 : edgeStrip)
      : Placement.horizontal ? barInset + 8
      : panelOpen ? implicitWidth
      : Math.ceil(Theme.sidebarOuterMargin + Math.max(cardWidth,
          workspacesCard.width, mediaCard.width, controls.width) + 8)
  readonly property rect inputRect: Placement.horizontal
      ? Qt.rect(0, Placement.atBottom ? height - inputDepth : 0, width, inputDepth)
      : Qt.rect(Placement.mirrored ? width - inputDepth : 0, 0, inputDepth, height)
  // An auto-hidden bar keeps its gap, so crossing it does not hide the bar.
  readonly property rect gapRect: {
    if (Placement.horizontal || hides) return Qt.rect(0, 0, 0, 0);
    const top = Math.ceil(mainStack.y + mainStack.height);
    return Qt.rect(0, top, width, Math.max(0, Math.floor(bottomStack.y) - top));
  }
  // Only the side layouts need this; a horizontal bar has no gap in its input.
  readonly property rect pinnedRect: Placement.horizontal || !revealed ? Qt.rect(0, 0, 0, 0)
      : Qt.rect(pinnedCard.x, pinnedCard.y, pinnedCard.width, pinnedCard.height)
  readonly property real pinnedCenterX: horizontalBar.item ? horizontalBar.item.pinnedCenterX : 0
  readonly property real pinnedCenterY: pinnedCard.y + pinnedCard.height / 2
  readonly property BarMask screenMask: BarMask {
    bar: root
    offsetX: Placement.mirrored ? root.screen.width - root.width : 0
    offsetY: Placement.atBottom ? root.screen.height - root.height : 0
  }

  // Place a popup of the given size beside the bar, in screen coordinates.
  // "along" is the center of the card it belongs to.
  function popupX(size, along) {
    if (Placement.horizontal)
      return Math.round(Math.max(10, Math.min(screen.width - 10 - size, along - size / 2)));
    return Placement.mirrored ? screen.width - barInset - 10 - size : barInset + 10;
  }
  function popupY(size, along) {
    if (!Placement.horizontal)
      return Math.max(10, Math.min(screen.height - 10 - size, along - size / 2));
    return Placement.atBottom ? screen.height - barInset - 10 - size : barInset + 10;
  }
  function panelX(panel) {
    return Placement.horizontal ? width - Theme.sidebarOuterMargin - panel.width
        : Placement.mirrored ? width - barInset - Theme.sidebarCardGap - PanelStyle.width
        : barInset + Theme.sidebarCardGap;
  }
  function panelY(panel) {
    return Placement.position === "top" ? barInset - 4
        : height - panel.height - (Placement.atBottom ? barInset + Theme.sidebarCardGap : Theme.sidebarOuterMargin);
  }
  readonly property int panelOrigin: Placement.position === "left" ? Item.BottomLeft
      : Placement.position === "top" ? Item.TopRight : Item.BottomRight

  readonly property real cardWidth: Theme.lerp(Theme.sidebarCardExpandedWidth,
      Theme.sidebarCardCollapsedWidth, Theme.collapseWidth(collapseProgress))
  readonly property real notificationCardCenterY: mainStack.y + notificationCard.y + 24
  readonly property real notificationCardCenterX: horizontalBar.item ? horizontalBar.item.notificationCenterX : 0
  readonly property bool fullscreenCovered: controls.fullscreenCovered

  readonly property bool panelOpen: wifiPanel.opened || vpnPanel.opened || audioPanel.opened || bluetoothPanel.opened
  readonly property var activePanel: wifiPanel.opened ? wifiPanel : vpnPanel.opened ? vpnPanel : audioPanel.opened ? audioPanel : bluetoothPanel.opened ? bluetoothPanel : null
  property string pendingPanel: ""
  readonly property var panels: ({wifi: wifiPanel, vpn: vpnPanel, audio: audioPanel, bluetooth: bluetoothPanel})

  function dismissPanels() {
    panelSwitchDelay.stop();
    pendingPanel = "";
    for (const panel of Object.values(panels)) panel.closeAll();
  }

  function togglePanel(name) {
    const panel = panels[name];
    if (!panel) return;
    const wasOpen = panel.opened;
    const wasVisible = Object.values(panels).some(item => item.visible);
    dismissPanels();
    if (wasOpen) return;
    Settings.State.close();
    popup = "";
    Notifications.State.closePanel();
    if (wasVisible) {
      pendingPanel = name;
      panelSwitchDelay.restart();
    } else panel.open();
  }

  function togglePopup(name) {
    dismissPanels();
    Notifications.State.closePanel();
    popup = popup === name ? "" : name;
  }

  // Only a surface with keyboard focus is told that Shift is held. Accept focus
  // for a click on the pinned apps, then give it back for the app being opened.
  // Hover alone can miss a bar that slid in under a resting pointer, so a press
  // asks for focus as well.
  readonly property bool pinnedHovered: horizontalBar.item ? horizontalBar.item.pinnedHovered : pinnedCard.hovered
  readonly property bool pinnedPressed: horizontalBar.item ? horizontalBar.item.pinnedPressed : pinnedCard.pressed
  Timer { id: focusRelease; interval: 300 }

  function launch(entry, mode) {
    popup = "";
    focusRelease.restart();
    if (mode === "below") NiriMsg.launchBelow(screen.name, () => entry.execute());
    else if (mode === "new") entry.execute();
    else NiriMsg.openApp(entry);
  }

  Timer {
    id: panelSwitchDelay
    interval: 200
    onTriggered: {
      const panel = root.panels[root.pendingPanel];
      if (panel) panel.open();
      root.pendingPanel = "";
    }
  }

  Connections {
    target: Settings.State
    function onOpening() {
      root.dismissPanels();
      root.popup = "";
      Notifications.State.closePanel();
    }
  }
  Connections {
    target: Notifications.State
    function onPanelOpenChanged() { if (Notifications.State.panelOpen) root.popup = ""; }
  }
  Connections {
    target: Bluetooth.State
    function onPanelCommand(command, outputName) {
      if (Displays.sidebarFor(outputName) !== root.screen.name) return;
      if (command === "close") bluetoothPanel.closeAll();
      else if (command === "toggle" || !bluetoothPanel.opened) root.togglePanel("bluetooth");
    }
  }
  Connections {
    target: Audio.State
    function onKeyboardOutputVolumeChanged(value) {
      if (NiriMsg.focusedOutputName === "" || root.screen.name === Displays.sidebarFor(NiriMsg.focusedOutputName))
        root.activeControls.showKeyboardVolume();
    }
  }

  color: "transparent"
  BackgroundEffect.blurRegion: Theme.translucent && reveal > 0.001 ? cardBlur : null
  onHeightChanged: cardBlur.changed()
  Region {
    id: cardBlur
    regions: (horizontalBar.item ? horizontalBar.item.blurRegions
        : [timeCard.blurRegion, workspacesCard.blurRegion, mediaCard.blurRegion,
           notificationCard.blurRegion, installsCard.blurRegion, controls.blurRegion, pinnedCard.blurRegion])
        .concat([wifiPanel.blurRegion, vpnPanel.blurRegion, audioPanel.blurRegion, bluetoothPanel.blurRegion])
  }
  // Never resize the surface while it is visible: content placed from its right
  // or bottom edge would show in the wrong spot until the next frame. It always
  // has room for a panel, and only the input area changes.
  implicitWidth: Theme.sidebarOuterMargin + Theme.sidebarCardExpandedWidth + Theme.sidebarCardGap
      + wifiPanel.width + 67
  mask: BarMask { bar: root }
  implicitHeight: screen.height
  anchors {
    left: !Placement.mirrored
    right: Placement.position !== "left"
    top: !Placement.atBottom
    bottom: Placement.position !== "top"
  }
  // Fullscreen windows are drawn above the top layer.
  WlrLayershell.layer: fullscreenCovered ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.namespace: "pond-sidebar"
  readonly property int focusMode: workspacesCard.dragSession.active || (pinnedPressed && !focusRelease.running)
      ? WlrKeyboardFocus.Exclusive
      : panelOpen || (pinnedHovered && !focusRelease.running) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  WlrLayershell.keyboardFocus: focusMode
  WlrLayershell.exclusionMode: ExclusionMode.Normal
  exclusiveZone: Placement.autohide ? 0 : Placement.horizontal ? Placement.reserved
      : Theme.sidebarOuterMargin + (expanded
      ? Theme.sidebarCardExpandedWidth : Theme.sidebarCardCollapsedWidth)
  Behavior on collapseProgress { Motion {} }

  Column {
    id: mainStack
    visible: !Placement.horizontal
    x: Placement.mirrored ? root.width - root.barInset + root.slide : Theme.sidebarOuterMargin - root.slide
    y: Theme.sidebarOuterMargin
    spacing: Theme.sidebarCardGap

    Calendar.Clock {
      id: timeCard
      width: root.cardWidth
      collapseProgress: root.collapseProgress
      onClicked: root.togglePopup("calendar")
      onBatteryClicked: root.togglePopup("battery")
    }

    Minimap.Map {
      id: workspacesCard
      screen: root.screen
      collapseProgress: root.collapseProgress
      maximumHeight: Math.max(64,
          bottomStack.y - Theme.sidebarCardGap - mainStack.y - pinnedCard.height - Theme.sidebarCardGap
          - timeCard.height - mediaCard.height - notificationCard.height - installsCard.height
          - (keyboardFeedback.visible ? keyboardFeedback.height + Theme.sidebarCardGap : 0)
          - Theme.sidebarCardGap * (2 + (mediaCard.visible ? 1 : 0) + (installsCard.visible ? 1 : 0)))
      onFocusRequested: workspaceId => NiriMsg.focusWorkspace(workspaceId)
      onWindowRequested: windowId => NiriMsg.focusWindow(windowId)
      onAddRequested: workspaceId => NiriMsg.openLauncher(workspaceId)
    }

    Media.Player {
      id: mediaCard
      collapseProgress: root.collapseProgress
    }

    Notifications.SidebarCard {
      id: notificationCard
      width: root.cardWidth
      collapseProgress: root.collapseProgress
      onPanelRequested: { root.dismissPanels(); Notifications.State.togglePanel(root.screen.name); }
    }

    Installs.SidebarCard {
      id: installsCard
      width: root.cardWidth
      collapseProgress: root.collapseProgress
    }
    KeyboardFeedback {
      id: keyboardFeedback
      screen: root.screen
      collapseProgress: root.floating ? 1 : root.collapseProgress
      expandedTopMargin: mainStack.y + keyboardFeedback.y
    }
  }

  TapHandler {
    enabled: root.panelOpen
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    gesturePolicy: TapHandler.DragThreshold
    property var panelAtPress: null
    onPressedChanged: if (pressed) panelAtPress = root.activePanel
    onTapped: eventPoint => {
      const panel = root.activePanel;
      if (!panel || panel !== panelAtPress) return;
      const point = panel.mapFromItem(null, eventPoint.scenePosition);
      if (!panel.childAt(point.x, point.y))
        root.dismissPanels();
    }
  }

  Wifi.Panel {
    id: wifiPanel
    x: root.panelX(wifiPanel)
    y: root.panelY(wifiPanel)
    z: 80
    transformOrigin: root.panelOrigin
  }

  Vpn.Panel {
    id: vpnPanel
    x: root.panelX(vpnPanel)
    y: root.panelY(vpnPanel)
    z: 80
    transformOrigin: root.panelOrigin
  }

  Audio.Panel {
    id: audioPanel
    x: root.panelX(audioPanel)
    y: root.panelY(audioPanel)
    z: 80
    transformOrigin: root.panelOrigin
  }

  Bluetooth.Panel {
    id: bluetoothPanel
    x: root.panelX(bluetoothPanel)
    y: root.panelY(bluetoothPanel)
    z: 80
    transformOrigin: root.panelOrigin
  }

  Apps.PinnedCard {
    id: pinnedCard
    visible: !Placement.horizontal
    collapseProgress: root.collapseProgress
    pickerOpen: root.popup === "apps"
    outputName: root.screen.name
    onPickerRequested: root.togglePopup("apps")
    onLaunchRequested: (entry, mode) => root.launch(entry, mode)
    x: mainStack.x
    // Centered on the screen unless the stacks above or below need the room.
    y: Math.round(Math.max(mainStack.y + mainStack.height + Theme.sidebarCardGap,
        Math.min(bottomStack.y - Theme.sidebarCardGap - height, (root.height - height) / 2)))
    // Leave the workspaces at least 160px.
    maximumLength: Math.max(48, bottomStack.y - mainStack.y - timeCard.height - mediaCard.height
        - notificationCard.height - installsCard.height - 160 - 6 * Theme.sidebarCardGap)
  }

  Column {
    id: bottomStack
    visible: !Placement.horizontal
    onYChanged: cardBlur.changed()
    x: mainStack.x
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Theme.sidebarOuterMargin
    width: controls.width
    spacing: Theme.sidebarCardGap
    Screenshot.Preview {
      width: root.cardWidth
      outputName: root.screen.name
      collapsed: root.collapseProgress > 0.5
    }
    BrightnessFeedback {
      screen: root.screen
      collapseProgress: root.floating ? 1 : root.collapseProgress
      expandedBottomMargin: Theme.sidebarOuterMargin + controls.height + 8
    }
    BottomControls {
      id: controls
      collapseProgress: root.collapseProgress
      floating: root.floating
      wifiOpen: wifiPanel.opened
      bluetoothOpen: bluetoothPanel.opened
      vpnOpen: vpnPanel.opened
      soundOpen: audioPanel.opened
      settingsOpen: Settings.State.opened && Settings.State.outputName === root.screen.name
      shellFocused: root.focusMode !== WlrKeyboardFocus.None || root.held
      onWifiClicked: root.togglePanel("wifi")
      onBluetoothClicked: root.togglePanel("bluetooth")
      onVpnClicked: root.togglePanel("vpn")
      onSoundClicked: root.togglePanel("audio")
      onSettingsClicked: Settings.State.toggle(root.screen.name)
      onCollapseClicked: root.toggleRequested()
    }
  }

  // Top and bottom use a single 48px row instead of the two card stacks.
  Loader {
    id: horizontalBar
    active: Placement.horizontal
    x: Theme.sidebarOuterMargin
    y: Placement.atBottom ? root.height - root.barInset + root.slide : Theme.sidebarOuterMargin - root.slide
    width: root.width - 2 * Theme.sidebarOuterMargin
    height: Placement.barHeight
    sourceComponent: HorizontalBar { bar: root; settingsPanels: root.panels }
  }
}
