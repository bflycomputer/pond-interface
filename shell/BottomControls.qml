import QtQuick
import Quickshell
import Quickshell.Wayland
import "audio" as Audio
import "wifi" as Wifi

Card {
  id: root
  property real collapseProgress: 0
  // A horizontal bar has no room to grow, so it keeps the buttons only.
  property bool horizontal: false
  property bool barCollapsed: collapseProgress >= 0.5
  // Show volume feedback centered on the screen instead of in or beside the card.
  property bool floating: false
  signal collapseClicked
  readonly property real widthProgress: Theme.collapseWidth(collapseProgress)
  readonly property real heightProgress: Theme.collapseHeight(collapseProgress)
  width: Theme.lerp(156, 48, widthProgress)
  height: Theme.lerp(openExpandedHeight, 168, heightProgress)
  contentClipped: false
  radius: Theme.translucent ? Theme.lerp(12, 16, heightProgress) : Theme.sidebarCardRadius

  property bool wifiOpen: false
  property bool soundOpen: false
  property bool settingsOpen: false
  property bool wifiHoverRetained: false
  property bool keyboardVolumeVisible: false
  // While the shell holds keyboard focus niri reports no active window. Keep the
  // last one then: otherwise the bar drops under a fullscreen window, focus goes
  // back to that window, the bar rises again, and it flickers.
  property bool shellFocused: false
  onShellFocusedChanged: if (!shellFocused) focusGrace.restart()
  Timer { id: focusGrace; interval: 300 }
  property QtObject lastToplevel: null
  Connections {
    target: ToplevelManager
    function onActiveToplevelChanged() {
      if (ToplevelManager.activeToplevel !== null) root.lastToplevel = ToplevelManager.activeToplevel;
    }
  }
  readonly property var activeToplevel: ToplevelManager.activeToplevel
      ?? (shellFocused || focusGrace.running ? lastToplevel : null)
  readonly property bool fullscreenCovered: activeToplevel !== null && activeToplevel.fullscreen
      && QsWindow.window !== null && activeToplevel.screens.some(s => s.name === QsWindow.window.screen.name)
  readonly property bool collapsed: collapseProgress >= 0.56
  readonly property bool besideSidebar: collapsed && !fullscreenCovered && !floating
  readonly property bool collapsedVolumeVisible: (collapsed || fullscreenCovered || floating) && keyboardVolumeVisible && !soundOpen
  // Wi-Fi metrics and the compact sound control share the same staged exit:
  // fade the content, hold the shell, then collapse its height.
  property bool hoverHeightRetained: false
  property string displayedReveal: ""
  readonly property bool wifiContentVisible: displayedReveal === "wifi"
  readonly property bool soundSliderContentVisible: displayedReveal === "sound"
  readonly property string requestedReveal: horizontal ? "" : wifiPresentationRequested ? "wifi"
      : soundSliderRequested ? "sound" : ""
  signal wifiClicked
  signal settingsClicked
  signal soundClicked

  property bool wifiButtonHovered: false
  property bool soundButtonHovered: false
  readonly property bool wifiHovered: wifiButtonHovered
      || (wifiHoverRetained && panelHover.hovered)
  readonly property bool noInternet: Wifi.State.internetUnavailable
      && (Wifi.State.wifiConnected || Wifi.State.wiredConnected)
  // The compact slider belongs only to the sound control. Keep it open while
  // the pointer moves onto the revealed slider or drags it past its ends, but
  // not merely because the pointer remains somewhere else inside the settings card.
  readonly property bool soundHovered: soundButtonHovered
      || compactSoundSlider.hovered || compactSoundSlider.pressed
  readonly property bool wifiPresentationRequested: wifiHovered || wifiOpen
  readonly property bool wifiMetricsVisible: wifiMetrics.visible
  onWifiMetricsVisibleChanged: Wifi.State.setRateConsumer(root, wifiMetricsVisible)
  Component.onCompleted: {
    Wifi.State.setRateConsumer(root, wifiMetricsVisible);
    lastToplevel = ToplevelManager.activeToplevel;
  }
  Component.onDestruction: Wifi.State.setRateConsumer(root, false)
  readonly property bool soundSliderRequested: !soundOpen && !wifiPresentationRequested
      && collapseProgress <= 0.001
      && (soundHovered || keyboardVolumeVisible)
  readonly property int openExpandedHeight:
      hoverHeightRetained ? 80 : 48

  onWifiButtonHoveredChanged: {
    if (wifiButtonHovered) {
      wifiHoverRetained = true;
    }
  }

  onSoundButtonHoveredChanged: {
    if (soundButtonHovered) {
      wifiHoverRetained = false;
    }
  }

  onSoundOpenChanged: {
    if (soundOpen) {
      keyboardVolumeVisible = false;
      keyboardVolumeTimer.stop();
    }
  }

  // Moving controls can transfer hover twice in one event; use the final target.
  onRequestedRevealChanged: Qt.callLater(syncReveal)
  function syncReveal() {
    if (requestedReveal === "") {
      displayedReveal = "";
      revealExit.restart();
      return;
    }
    revealExit.stop();
    hoverHeightRetained = true;
    displayedReveal = requestedReveal;
  }

  HoverHandler {
    id: panelHover
    onHoveredChanged: {
      if (!hovered)
        root.wifiHoverRetained = false;
    }
  }

  Slider {
    id: compactSoundSlider
    z: 2
    x: 12
    y: 4
    width: 132
    height: 32
    externalValue: Audio.State.outputVolume
    muted: Audio.State.outputMuted
    trackColor: Theme.colors.sidebarSliderTrack
    interactive: root.soundSliderRequested
    hoverEnabled: root.soundSliderContentVisible
    visible: opacity > 0.001
    opacity: root.soundSliderContentVisible ? 1 : 0
    wheelEnabled: true
    stepSize: 0.01
    onMoved: Audio.State.setOutputVolume(compactSoundSlider.value)

  }

  LazyLoader {
    active: root.collapsedVolumeVisible
    PanelWindow {
      id: volumeWindow
      readonly property real cardX: root.besideSidebar
          ? (Placement.mirrored
              ? screen.width - Theme.sidebarOuterMargin - root.width - 4 - Theme.sidebarCardExpandedWidth
              : Theme.sidebarOuterMargin + root.width + 4)
          : Math.round((screen.width + Placement.centerShift - Theme.sidebarCardExpandedWidth) / 2)
      readonly property real cardBottom: root.besideSidebar ? Math.round(Theme.sidebarOuterMargin + root.height - 46 - 36) : 40 + Placement.bottomInset
      screen: root.QsWindow.window ? root.QsWindow.window.screen : null
      color: "transparent"
      BackgroundEffect.blurRegion: Theme.translucent ? volumeCard.blurRegion : null
      implicitWidth: Math.min(screen.width, cardX + Theme.sidebarCardExpandedWidth + 67)
      implicitHeight: cardBottom + 36 + 67
      anchors { left: true; bottom: true }
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "pond-volume"
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      mask: Region {}

      Item {
        x: volumeWindow.cardX
        y: 67
        width: Theme.sidebarCardExpandedWidth
        height: 36
        Shadow {
          anchors.fill: parent
          cornerRadius: PanelStyle.radius
          shadows: PanelStyle.controlShadows
        }
        Card {
          id: volumeCard
          anchors.fill: parent
          radius: PanelStyle.radius
          classicColor: PanelStyle.surface
        }
        Slider {
          x: 12
          width: 132
          height: 32
          externalValue: Audio.State.outputVolume
          muted: Audio.State.outputMuted
          trackColor: Theme.colors.sidebarSliderTrack
          interactive: false
          hoverEnabled: false
        }
      }
    }
  }

  Behavior on height {
    // Hover expansion needs its short local animation, but the sidebar
    // collapse is already animated by collapseProgress. Letting both animate
    // the same height makes the card shell trail behind the four moving
    // controls during the horizontal-to-vertical transition.
    enabled: root.collapseProgress <= 0.001
    NumberAnimation {
      duration: PanelStyle.controlDuration
      easing.type: Easing.OutCubic
    }
  }

  Text {
    id: noInternetLabel
    anchors.horizontalCenter: parent.horizontalCenter
    y: 14.5 + noInternetMetrics.capitalHeight - baselineOffset
    text: "No internet"
    color: Theme.colors.text
    font.family: Theme.fontFamily
    font.weight: Font.Medium
    font.pixelSize: 13
    opacity: root.noInternet && root.wifiContentVisible
        && root.collapseProgress <= 0.001 ? 0.6 : 0
    visible: opacity > 0
    FontMetrics { id: noInternetMetrics; font: noInternetLabel.font }
  }

  Row {
    id: wifiMetrics
    anchors.horizontalCenter: parent.horizontalCenter
    y: 12
    height: 19
    spacing: 8
    opacity: root.wifiContentVisible && !root.noInternet
        && root.collapseProgress <= 0.001 ? 1 : 0
    visible: opacity > 0


    Row {
      height: 19
      spacing: 4
      opacity: 0.6
      Image {
        width: 14
        height: 14
        anchors.verticalCenter: parent.verticalCenter
        source: Qt.resolvedUrl("assets/wifi/upload.svg")
      }
      Text {
        height: 19
        text: Wifi.State.uploadRate
        color: Theme.colors.text
        font.family: Theme.fontFamily
        font.weight: Font.Medium
        font.pixelSize: 13
        verticalAlignment: Text.AlignVCenter
      }
    }

    Rectangle {
      width: 1
      height: 14
      anchors.verticalCenter: parent.verticalCenter
      color: Theme.sidebarForeground
      opacity: 0.24
    }

    Row {
      height: 19
      spacing: 4
      opacity: 0.6
      Image {
        width: 14
        height: 14
        anchors.verticalCenter: parent.verticalCenter
        source: Qt.resolvedUrl("assets/wifi/download.svg")
      }
      Text {
        height: 19
        text: Wifi.State.downloadRate
        color: Theme.colors.text
        font.family: Theme.fontFamily
        font.weight: Font.Medium
        font.pixelSize: 13
        verticalAlignment: Text.AlignVCenter
      }
    }
  }

  readonly property var icons: [
      { icon: Wifi.State.statusIcon,
        width: Wifi.State.statusIcon.startsWith("wifi/signal-") ? 13.9972 : 14,
        height: Wifi.State.statusIcon.startsWith("wifi/signal-") ? 10.2141 : 14 },
      { icon: "sound.svg", width: 14, height: 14 },
      { icon: "settings.svg", width: 13.6667, height: 11.9167 },
      { icon: "", width: 10.1572, height: 12.3327 }
  ]
  Repeater {
    model: 7
    IconButton {
      id: action
      required property int index
      readonly property bool vertical: index > 3
      readonly property int slot: vertical ? index - 4 : index
      readonly property var modelData: root.icons[slot]
      opacity: !vertical && slot === 3 ? 1
          : vertical ? (root.collapsed ? Theme.clamp01((y + 8) / 12) : 0)
          : Theme.clamp01((x + 8) / 12)
      visible: opacity > 0.001
      x: vertical ? 4 : [4, 42, 78, 114][slot] - 110 * root.widthProgress
      y: vertical ? root.height - 44 - (3 - slot) * 40 : root.height - 44
      width: vertical ? 40 : Theme.lerp(slot === 0 || slot === 3 ? 38 : 36, 40, root.widthProgress)
      height: 40
      enabled: opacity > 0.5
      onHoveredChanged: {
        if (slot === 0) root.wifiButtonHovered = hovered;
        else if (slot === 1) root.soundButtonHovered = hovered;
      }
      readonly property bool selected: slot === 0 ? root.wifiOpen : slot === 1 ? root.soundOpen : slot === 2 && root.settingsOpen
      restingOpacity: selected || (slot === 1 && root.keyboardVolumeVisible)
          || (Theme.translucent && !root.soundSliderContentVisible) ? 1 : 0.6
      iconSource: modelData.icon ? Qt.resolvedUrl("assets/" + modelData.icon) : ""
      iconWidth: modelData.width
      iconHeight: modelData.height
      onClicked: {
        if (slot === 0) root.wifiClicked();
        else if (slot === 1) root.soundClicked();
        else if (slot === 2) root.settingsClicked();
        else root.collapseClicked();
      }
      Accessible.role: Accessible.Button
      Accessible.name: slot === 0 ? "Wi-Fi" : slot === 1 ? "Sound"
          : slot === 2 ? "Settings" : !root.barCollapsed ? "Collapse sidebar" : "Expand sidebar"
      Accessible.onPressAction: action.clicked()

      WheelHandler {
        enabled: action.slot === 1
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => Audio.State.adjustOutputVolume(
            (event.inverted ? -1 : 1) * event.angleDelta.y / 120 * 0.01)
      }

      Rectangle {
        anchors.fill: parent
        z: -1
        topLeftRadius: action.slot === 0 ? 12 : 4
        topRightRadius: action.slot === 0 ? Theme.lerp(4, 12, root.collapseProgress)
            : action.slot === 3 ? Theme.lerp(12, 4, root.collapseProgress) : 4
        bottomLeftRadius: action.slot === 0 ? Theme.lerp(12, 4, root.collapseProgress)
            : action.slot === 3 ? Theme.lerp(4, 12, root.collapseProgress) : 4
        bottomRightRadius: action.slot === 3 ? 12 : 4
        color: action.selected ? Theme.colors.sidebarButtonSelected
            : action.hovered ? Theme.colors.sidebarButtonHover : Theme.colors.sidebarButtonRest
        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
      }

      Repeater {
        model: action.slot === 3 ? 2 : 0
        Image {
          required property int index
          anchors.centerIn: parent
          anchors.horizontalCenterOffset: -0.1667
          width: 10.1572
          height: 12.3327
          source: "assets/navigation/collapse.svg"
          sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
          fillMode: Image.PreserveAspectFit
          rotation: (index === 0) !== Placement.mirrored ? 90 : -90
          readonly property real flipProgress: root.barCollapsed ? 1 : 0
          opacity: action.glyphOpacity * (index === 0 ? 1 - flipProgress : flipProgress)
          smooth: true
          antialiasing: true
        }
      }
    }
  }
  Timer {
    id: revealExit
    interval: PanelStyle.hoverCollapseDelay
    onTriggered: if (root.requestedReveal === "") root.hoverHeightRetained = false
  }

  Timer {
    id: keyboardVolumeTimer
    interval: 1200
    onTriggered: root.keyboardVolumeVisible = false
  }

  function showKeyboardVolume() {
    if (soundOpen)
      return;
    keyboardVolumeVisible = true;
    keyboardVolumeTimer.restart();
  }
}
