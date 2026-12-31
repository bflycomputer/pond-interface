pragma ComponentBehavior: Bound

import QtQuick
import "." as Settings
import ".." as Shell
import "appearance" as Appearance
import "customization" as Customization
import "display" as Display
import "information" as Information
import "manual" as Manual
import "system" as System
import "../battery" as Battery
import "../modules" as Modules
import "../updates" as Updates
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: root

  required property var menuScreen
  property var bar: null
  readonly property real barWidth: bar ? bar.cardWidth + 2 * Shell.Theme.sidebarOuterMargin : 0
  readonly property bool hidesWindows: Settings.State.customizing || Settings.State.page === "wallpaper"
  readonly property real leftInset: Settings.State.customizing ? barWidth : 0

  property bool presented: false
  property int revealStep: -1
  property var revealRanks: []
  readonly property int cardCount: primaryButtons.length + sessionButtons.length
  property string displayedPage: Settings.State.page || "appearance"

  readonly property bool targetOpen: Settings.State.opened
      && Settings.State.outputName === (menuScreen ? menuScreen.name : "")
  readonly property bool cardsOpen: targetOpen && Settings.State.page === ""
  readonly property bool modalOpen: targetOpen && Settings.State.page !== ""

  readonly property var primaryButtons: [
    {
      slot: 0, x: 0, y: 0, name: "Appearance", page: "appearance",
      source: Qt.resolvedUrl("../assets/settings/appearance.svg"),
      boxWidth: 48, boxHeight: 48, iconWidth: 48, iconHeight: 48
    },
    {
      slot: 1, x: 274, y: 0, name: "Bluetooth", page: "",
      source: Qt.resolvedUrl("../assets/settings/bluetooth.svg"),
      boxWidth: 30, boxHeight: 48, iconWidth: 30, iconHeight: 48
    },
    {
      slot: 2, x: 0, y: 274, name: "System", page: "system",
      source: Qt.resolvedUrl("../assets/settings/system.svg"),
      boxWidth: 48, boxHeight: 48, iconWidth: 42, iconHeight: 36
    },
    {
      slot: 3, x: 274, y: 274, name: "Information", page: "information",
      source: Qt.resolvedUrl("../assets/settings/information.svg"),
      boxWidth: 48, boxHeight: 48, iconWidth: 48, iconHeight: 48
    }
  ]

  readonly property var sessionButtons: [
    {
      slot: 4, y: 0, action: "lock", name: "Lock screen",
      source: Qt.resolvedUrl("../assets/lock.svg"),
      iconWidth: 32, iconHeight: 32,
      hover: "#FFE51D", control: "#632B0F", labelWidth: 170,
      dot: false
    },
    {
      slot: 5, y: 137, action: "suspend", name: "Sleep",
      source: Qt.resolvedUrl("../assets/settings/sleep.svg"),
      iconWidth: 32, iconHeight: 32,
      hover: "#E99FFF", control: "#681D4F", labelWidth: 74,
      dot: false
    },
    {
      slot: 6, y: 274, action: "reboot", name: "Restart",
      updatingName: "Restart after update", pendingName: "Restarting after update",
      source: Qt.resolvedUrl("../assets/settings/restart.svg"),
      iconWidth: 32, iconHeight: 32,
      hover: "#CEF058", control: "#1B322D", labelWidth: 99,
      dot: false
    },
    {
      slot: 7, y: 411, action: "shutdown", name: "Power off",
      updatingName: "Shutdown after update", pendingName: "Shutting down after update",
      source: Qt.resolvedUrl("../assets/settings/power.svg"),
      iconWidth: 32, iconHeight: 32,
      hover: "#FE6146", control: "#632B0F", labelWidth: 127,
      dot: true
    }
  ]

  screen: menuScreen
  visible: presented && !Appearance.State.pickingWallpaper && !System.Reader.authorizing
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? cardBlur : null
  onWidthChanged: cardBlur.changed()
  onHeightChanged: cardBlur.changed()
  Region {
    id: cardBlur
    regions: Array.from(composition.children).concat(profileSelector, tray, modal.item, modal.item?.action)
        .filter(Boolean).map(item => item.blurRegion).filter(Boolean)
  }

  anchors {
    left: true
    right: true
    top: true
    bottom: true
  }

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-settings-"
      + (screen ? screen.name : "unknown")
  WlrLayershell.keyboardFocus: root.targetOpen
      ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  mask: Region {
    x: 0
    y: 0
    width: root.presented ? root.width : 0
    height: root.presented ? root.height : 0
  }

  onTargetOpenChanged: {
    if (targetOpen)
      beginOpen();
    else
      beginClose();
  }
  onCardsOpenChanged: if (cardsOpen) beginOpen()
  Connections {
    target: Settings.State
    function onPageChanged() {
      // Retain the outgoing page until its exit transition finishes.
      if (Settings.State.page !== "") root.displayedPage = Settings.State.page;
    }
  }

  LazyLoader {
    active: root.visible && root.modalOpen && root.hidesWindows
    // niri's rule for this namespace draws the wallpaper here, over any windows.
    PanelWindow {
      screen: root.screen
      color: "transparent"
      anchors { left: true; right: true; top: true; bottom: true }
      margins.left: root.barWidth - Shell.Theme.sidebarOuterMargin
      mask: Region {}
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.namespace: "pond-hide-windows"
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
    }
  }
  Rectangle {
    anchors { fill: parent; leftMargin: root.leftInset }
    color: root.hidesWindows ? "black" : Settings.Style.overlay
    opacity: !root.targetOpen ? 0 : Settings.State.customizing ? 0.5
        : root.hidesWindows ? 0.3 : Settings.Style.overlayOpacity

    Behavior on opacity {
      NumberAnimation {
        duration: Settings.Style.closeDuration
        easing.type: Easing.OutCubic
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.targetOpen
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onClicked: Settings.State.close()
  }

  Item {
    id: composition
    z: 2
    width: 675
    height: 538
    anchors.centerIn: parent
    clip: false
    enabled: root.cardsOpen
    visible: opacity > 0
    opacity: root.cardsOpen ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic } }

    Repeater {
      model: root.primaryButtons

      delegate: CategoryButton {
        required property var modelData

        x: modelData.x
        y: modelData.y
        width: 264
        height: 264
        iconSource: modelData.source
        iconBoxWidth: modelData.boxWidth
        iconBoxHeight: modelData.boxHeight
        iconWidth: modelData.iconWidth
        iconHeight: modelData.iconHeight
        accessibleName: modelData.name
        onClicked: {
          if (modelData.page) Settings.State.openPage(modelData.page);
          else Settings.State.openBluetooth();
        }
        revealed: root.cardsOpen
            && root.revealStep >= root.revealRanks[modelData.slot]
      }
    }

    Repeater {
      model: root.sessionButtons

      delegate: SessionButton {
        required property var modelData
        readonly property bool afterUpdate: Updates.State.status === "updating" && !!modelData.updatingName

        x: 548
        y: modelData.y
        width: Settings.Style.sessionSize
        height: Settings.Style.sessionSize
        iconSource: modelData.source
        iconWidth: modelData.iconWidth
        iconHeight: modelData.iconHeight
        showStatusDot: modelData.dot
        highlighted: modelData.action === "reboot" && updateBadge.restartHovered
        hoverColor: modelData.hover
        hoverControlColor: modelData.control
        label: !afterUpdate ? modelData.name
            : Updates.State.pending === modelData.action ? modelData.pendingName : modelData.updatingName
        labelWidth: modelData.labelWidth
        accessibleName: modelData.name
        revealed: root.cardsOpen
            && root.revealStep >= root.revealRanks[modelData.slot]
        onClicked: afterUpdate ? Updates.State.after(modelData.action)
            : Settings.State.requestSessionAction(modelData.action)
      }
    }
  }

  Updates.Badge {
    id: updateBadge
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 15
    visible: root.cardsOpen && status !== ""
  }

  Battery.ProfileSelector {
    id: profileSelector
    z: 2
    anchors.right: parent.right
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    enabled: root.cardsOpen
    visible: opacity > 0
    opacity: root.cardsOpen ? 1 : 0
    Keys.onEscapePressed: Settings.State.close()
    Behavior on opacity {
      NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic }
    }
  }

  Tray {
    id: tray
    z: 3
    anchors.fill: parent
    enabled: root.cardsOpen
    visible: opacity > 0
    opacity: root.cardsOpen ? 1 : 0
    Behavior on opacity {
      NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic }
    }
  }

  // Keep navigation, transitions, and outside-click dismissal in the host.
  Loader {
    id: modal
    z: 3
    anchors { centerIn: parent; horizontalCenterOffset: root.leftInset / 2 }
    active: root.presented && (root.modalOpen || opacity > 0)
    sourceComponent: ({
      wallpaper: wallpaperPage, information: informationPage, manual: manualPage, display: displayPage, arrange: arrangePage,
      system: systemPage, mouse: mousePage, keybinds: keybindsPage, password: passwordPage, security: securityPage, fingerprints: fingerprintsPage, enroll: enrollPage,
      lock: lockPage, keyboard: keyboardPage, time: timePage, timezone: timezonePage, updates: updatesPage,
      customization: customizationPage, modules: modulesPage, module: modulePage
    })[root.displayedPage] || appearancePage
    enabled: root.modalOpen
    opacity: root.modalOpen ? 1 : 0
    scale: root.modalOpen ? 1 : 0.96
    Behavior on opacity {
      enabled: root.displayedPage !== "appearance"
      NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic }
    }
    Behavior on scale { NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic } }
    onLoaded: item.forceActiveFocus()
    onXChanged: cardBlur.changed()
    onYChanged: cardBlur.changed()
    onScaleChanged: cardBlur.changed()
  }
  Rectangle {
    objectName: "settingsToast"
    z: 3
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: modal.top; anchors.bottomMargin: 32
    width: toastLabel.x + toastLabel.width + 12; height: 32; radius: 16
    color: Shell.Theme.colors.accent
    visible: opacity > 0
    opacity: toastTimer.running && root.modalOpen ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Settings.Style.closeDuration; easing.type: Easing.OutCubic } }
    Shell.Shadow { anchors.fill: parent; z: -1; cornerRadius: 16; shadows: Shell.PanelStyle.controlShadows }
    Image {
      x: 8; y: 6; width: 20; height: 20; sourceSize: Qt.size(40, 40)
      source: Qt.resolvedUrl("../assets/check.svg")
    }
    Text {
      id: toastLabel
      x: 34; anchors.baseline: parent.top; anchors.baselineOffset: 21
      color: "black"
      font.family: Shell.Theme.fontFamily; font.weight: Font.Medium; font.pixelSize: 13
    }
    Timer { id: toastTimer; interval: 3000 }
    Connections {
      target: Settings.State
      function onToast(text) { toastLabel.text = text; toastTimer.restart(); }
    }
  }
  Repeater {
    model: ScriptModel { values: root.modalOpen && ["customization", "modules"].includes(Settings.State.page) && root.bar ? Modules.State.order : [] }
    Customization.Number {
      required property string modelData
      required property int index
      readonly property var card: root.bar.modules[modelData]
      z: 2
      x: root.barWidth + 8
      y: root.bar.cardTop(card) + Math.min((card?.height ?? 0) / 2 - 15, 18)
      visible: card?.height > 0 && y >= 0 && y + height <= root.bar.cardsBottom
      number: index + 1
    }
  }
  Component {
    id: customizationPage
    Customization.Panel {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - root.barWidth - 60) / implicitWidth)
    }
  }
  Component {
    id: modulesPage
    Customization.Library {
      screen: root.menuScreen
      availableHeight: Math.max(200, Math.min(745, root.height - 70))
      scale: Math.min(1, (root.width - root.barWidth - 60) / implicitWidth)
    }
  }
  Component {
    id: modulePage
    Customization.Editor {
      screen: root.menuScreen
      availableHeight: Math.max(200, root.height - 200)
      scale: Math.min(1, (root.width - root.barWidth - 60) / implicitWidth)
    }
  }
  Component {
    id: displayPage
    Display.Panel {
      availableHeight: root.height - 80
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: arrangePage
    Display.Arrange {
      availableHeight: root.height - 80
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: appearancePage
    Appearance.Panel {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: wallpaperPage
    Appearance.WallpaperPicker {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: informationPage
    Information.Panel {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: systemPage
    System.Panel {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: mousePage
    System.Mouse {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: keybindsPage
    System.Keybinds {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: passwordPage
    System.Password {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: securityPage
    System.Security {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: fingerprintsPage
    System.Fingerprints {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: enrollPage
    System.Enroll {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: lockPage
    System.Lock {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: keyboardPage
    System.Picker {
      title: "Keyboard language"; placeholder: "Search languages"; multiple: true
      options: System.State.languages; selected: System.State.selectedLanguages
      onPicked: id => System.State.toggleLanguage(id)
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: timePage
    System.Time {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: timezonePage
    System.Picker {
      title: "Timezone"; placeholder: "Search timezone"
      options: System.State.timezones; selected: [System.State.timezone]
      onPicked: id => System.State.setTimezone(id)
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: updatesPage
    System.Updates {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  Component {
    id: manualPage
    Manual.Panel {
      availableHeight: Math.max(200, root.height - 70)
      scale: Math.min(1, (root.width - 60) / implicitWidth)
    }
  }
  TapHandler {
    enabled: root.targetOpen
    acceptedButtons: Qt.BackButton | Qt.ForwardButton
    onTapped: (point, button) => {
      if (button === Qt.ForwardButton) Settings.State.forward();
      else if (button === Qt.BackButton && root.modalOpen) modal.item.backRequested();
    }
  }
  Item {
    focus: root.cardsOpen
    Keys.onEscapePressed: Settings.State.close()
  }

  Timer {
    id: revealTimer
    interval: Settings.Style.staggerInterval
    repeat: true
    onTriggered: {
      if (root.revealStep >= root.cardCount - 1) {
        stop();
        return;
      }
      root.revealStep += 1;
    }
  }

  Timer {
    id: closeCleanup
    interval: Settings.Style.closeDuration
    onTriggered: {
      if (!root.targetOpen)
        root.presented = false;
    }
  }

  function beginOpen() {
    closeCleanup.stop();
    revealTimer.stop();
    revealRanks = shuffledRanks();
    revealStep = -1;
    presented = true;
    Qt.callLater(function() {
      if (!root.targetOpen)
        return;
      root.revealStep = 0;
      revealTimer.restart();
    });
  }

  function beginClose() {
    revealTimer.stop();
    revealStep = -1;
    if (presented)
      closeCleanup.restart();
  }

  function shuffledRanks() {
    const order = Array.from({length: root.cardCount}, (_, index) => index);
    for (let index = order.length - 1; index > 0; --index) {
      const other = Math.floor(Math.random() * (index + 1));
      const held = order[index];
      order[index] = order[other];
      order[other] = held;
    }
    return order;
  }
}
