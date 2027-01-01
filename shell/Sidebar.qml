import QtQuick
import Quickshell
import Quickshell.Wayland
import "audio" as Audio
import "bluetooth" as Bluetooth
import "settings" as Settings
import "wifi" as Wifi
import "modules" as Modules
import "notifications" as Notifications
import "installs" as Installs
import Pond.Screenshot as Screenshot

PanelWindow {
  id: root
  required property bool expanded
  property string popup: ""
  property Item popupCard
  readonly property real popupY: popupCard === controls ? bottomStack.y + controls.y : cardTop(popupCard)
  property real collapseProgress: expanded ? 0 : 1
  signal toggleRequested
  readonly property real cardWidth: Theme.lerp(Theme.sidebarCardExpandedWidth,
      Theme.sidebarCardCollapsedWidth, Theme.collapseWidth(collapseProgress))
  property var modules: ({})
  readonly property real notificationCardCenterY: cardTop(modules.notifications) + 24
  readonly property alias cardsBottom: scroll.height
  readonly property bool notificationPreviewFits: notificationCardCenterY >= 24
      && notificationCardCenterY - 24 + modules.notifications?.item.previewHeight + Theme.sidebarCardGap <= bottomStack.y
  readonly property bool fullscreenCovered: controls.fullscreenCovered
  readonly property bool customizing: Settings.State.opened && Settings.State.customizing
      && Settings.State.outputName === screen.name

  readonly property real panelX: Theme.sidebarOuterMargin + cardWidth + Theme.sidebarCardGap
  readonly property bool panelOpen: wifiPanel.opened || audioPanel.opened || bluetoothPanel.opened
  readonly property var activePanel: wifiPanel.opened ? wifiPanel : audioPanel.opened ? audioPanel : bluetoothPanel.opened ? bluetoothPanel : null
  property string pendingPanel: ""
  readonly property var panels: ({wifi: wifiPanel, audio: audioPanel, bluetooth: bluetoothPanel})

  function cardTop(card) {
    return mainStack.y + (card?.y ?? 0) - scroll.contentY;
  }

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

  function togglePopup(name, card) {
    dismissPanels();
    Notifications.State.closePanel();
    popup = popup === name && popupCard === card ? "" : name;
    popupCard = card;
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
        controls.showKeyboardVolume();
    }
  }

  color: "transparent"
  BackgroundEffect.blurRegion: Theme.translucent ? cardBlur : null
  onHeightChanged: cardBlur.changed()
  Region {
    id: cardBlur
    regions: Object.values(root.modules).map(module => module.item?.blurRegion).filter(Boolean).concat(
      installsCard.blurRegion, belowCards, controls.blurRegion,
      wifiPanel.blurRegion, audioPanel.blurRegion, bluetoothPanel.blurRegion)
  }
  Region {
    id: belowCards
    y: Math.ceil(scroll.height)
    width: root.width
    height: root.height - y
    intersection: Intersection.Subtract
  }
  // Keep compositor resizes out of the card animation; only the input area shrinks.
  implicitWidth: Math.ceil(Math.max(Theme.sidebarOuterMargin + Theme.sidebarCardExpandedWidth + Theme.sidebarFadeWidth,
      wifiPanel.visible ? panelX + wifiPanel.width + 67 : 0,
      audioPanel.visible ? panelX + audioPanel.width + 67 : 0,
      bluetoothPanel.visible ? panelX + bluetoothPanel.width + 67 : 0))
  mask: Region {
    width: root.panelOpen ? root.implicitWidth : Math.ceil(Theme.sidebarOuterMargin + Math.max(root.cardWidth, controls.width) + 8)
    height: root.height
    // Let the background receive clicks between the card stacks.
    Region {
      y: Math.ceil(mainStack.y + mainStack.height)
      width: root.width
      height: Math.max(0, Math.floor(bottomStack.y) - y)
      intersection: Intersection.Subtract
    }
    // Region.item can retain the opening animation's scaled bounds and leave
    // the close button outside the input mask. Track the panel bounds directly.
    Region {
      x: root.activePanel ? root.activePanel.x : 0
      y: root.activePanel ? root.activePanel.y : 0
      width: root.activePanel ? root.activePanel.width : 0
      height: root.activePanel ? root.activePanel.height : 0
    }
  }
  anchors { left: true; top: true; bottom: true }
  WlrLayershell.layer: controls.settingsOpen && Settings.State.hidesWindows
      ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.namespace: "pond-sidebar"
  WlrLayershell.keyboardFocus: modules.minimap?.item.dragSession.active
      ? WlrKeyboardFocus.Exclusive : panelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  WlrLayershell.exclusionMode: ExclusionMode.Normal
  exclusiveZone: Theme.sidebarOuterMargin + (expanded
      ? Theme.sidebarCardExpandedWidth : Theme.sidebarCardCollapsedWidth)
  Behavior on collapseProgress { Motion {} }

  Flickable {
    id: scroll
    width: parent.width
    height: root.height - Theme.sidebarOuterMargin - controls.height
    contentHeight: mainStack.y + mainStack.height + Theme.sidebarCardGap
    interactive: contentHeight > height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    acceptedButtons: Qt.NoButton
    onContentYChanged: cardBlur.changed()
    ScrollWheel { view: scroll }

    function reveal(item) {
      const y = item.mapToItem(contentItem, 0, 0).y;
      contentY = Math.round(Math.min(y - mainStack.y,
          Math.max(contentY, y + item.height + Theme.sidebarCardGap - height)));
    }

    Column {
      id: mainStack
      x: Theme.sidebarOuterMargin
      y: Theme.sidebarOuterMargin
      spacing: Theme.sidebarCardGap
      move: Transition {
        enabled: root.customizing
        NumberAnimation { property: "y"; duration: 180; easing { type: Easing.BezierSpline; bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
      }

      Repeater {
        model: ScriptModel { values: Modules.State.order }
        Modules.Module {
          id: module
          required property string modelData
          key: modelData
          width: root.cardWidth
          screen: root.screen
          collapseProgress: root.collapseProgress
          previewFits: root.notificationPreviewFits
          onYChanged: cardBlur.changed()
          onPopupRequested: name => root.togglePopup(name, module)
          onNotificationsRequested: { root.dismissPanels(); Notifications.State.togglePanel(root.screen.name); }
          onRevealRequested: item => { if (!root.expanded) scroll.reveal(item); }
        }
        onItemAdded: (index, item) => root.modules = Object.assign({}, root.modules, {[item.key]: item})
        onItemRemoved: (index, item) => {
          const next = Object.assign({}, root.modules);
          delete next[item.key];
          root.modules = next;
        }
      }

      Installs.SidebarCard {
        id: installsCard
        width: root.cardWidth
        collapseProgress: root.collapseProgress
      }
      KeyboardFeedback {
        id: keyboardFeedback
        screen: root.screen
        collapseProgress: root.collapseProgress
        expandedTopMargin: Math.min(mainStack.y + keyboardFeedback.y - scroll.contentY,
            scroll.height - Theme.sidebarCardGap - height)
      }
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
    x: root.panelX
    z: 80
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Theme.sidebarOuterMargin
  }

  Audio.Panel {
    id: audioPanel
    x: root.panelX
    z: 80
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Theme.sidebarOuterMargin
  }

  Bluetooth.Panel {
    id: bluetoothPanel
    x: root.panelX
    z: 80
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Theme.sidebarOuterMargin
  }

  Column {
    id: bottomStack
    onYChanged: cardBlur.changed()
    x: Theme.sidebarOuterMargin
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
      collapseProgress: root.collapseProgress
      expandedBottomMargin: Theme.sidebarOuterMargin + controls.height + 8
    }
    BottomControls {
      id: controls
      collapseProgress: root.collapseProgress
      wifiOpen: wifiPanel.opened
      soundOpen: audioPanel.opened
      settingsOpen: Settings.State.opened && Settings.State.outputName === root.screen.name
      onWifiClicked: root.togglePanel("wifi")
      onSoundClicked: root.togglePanel("audio")
      onSettingsClicked: Settings.State.toggle(root.screen.name)
      onCollapseClicked: root.toggleRequested()
      onBatteryClicked: root.togglePopup("battery", controls)
    }
  }
}
