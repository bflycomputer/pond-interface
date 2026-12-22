import QtQuick
import "apps" as Apps
import "calendar" as Calendar
import "installs" as Installs
import "media" as Media
import "minimap" as Minimap
import "notifications" as Notifications
import "settings" as Settings
import Pond.Screenshot as Screenshot

// The sidebar's cards laid out along the top or bottom screen edge.
Item {
  id: root
  required property var bar
  required property var settingsPanels
  readonly property bool compact: !bar.expanded
  readonly property alias controls: controls
  readonly property real notificationCenterX: x + parent.x + endRow.x
      + notificationCard.x + notificationCard.width / 2
  readonly property bool pinnedHovered: pinnedCard.hovered
  readonly property bool pinnedPressed: pinnedCard.pressed
  readonly property real pinnedCenterX: x + parent.x + pinnedCard.x + pinnedCard.width / 2
  readonly property var blurRegions: [clock.blurRegion, map.blurRegion, player.blurRegion,
    installsCard.blurRegion, notificationCard.blurRegion, controls.blurRegion,
    pinnedCard.blurRegion]

  Row {
    id: startRow
    spacing: Theme.sidebarCardGap
    Calendar.BarClock {
      id: clock
      width: implicitWidth
      height: implicitHeight
      onClicked: root.bar.togglePopup("calendar")
      onBatteryClicked: root.bar.togglePopup("battery")
    }
    Minimap.BarMap {
      id: map
      screen: root.bar.screen
      compact: root.compact
      maximumWidth: root.width - clock.width - endRow.width - pinnedCard.width - 3 * Theme.sidebarCardGap
      onWidthChanged: blurRegion.changed()
      onFocusRequested: workspaceId => NiriMsg.focusWorkspace(workspaceId)
      onWindowRequested: windowId => NiriMsg.focusWindow(windowId)
      onAddRequested: workspaceId => NiriMsg.openLauncher(workspaceId)
    }
  }
  Apps.PinnedCard {
    id: pinnedCard
    horizontal: true
    pickerOpen: root.bar.popup === "apps"
    outputName: root.bar.screen.name
    onPickerRequested: root.bar.togglePopup("apps")
    onLaunchRequested: (entry, mode) => root.bar.launch(entry, mode)
    // Centered on the screen unless the cards on either side need the room.
    x: Math.round(Math.max(startRow.width + Theme.sidebarCardGap,
        Math.min(endRow.x - Theme.sidebarCardGap - width, (root.width - width) / 2)))
    // Leave the workspaces at least 120px.
    maximumLength: Math.max(48, root.width - clock.width - endRow.width - 120 - 3 * Theme.sidebarCardGap)
  }
  Row {
    id: endRow
    anchors.right: parent.right
    spacing: Theme.sidebarCardGap
    Screenshot.Preview { outputName: root.bar.screen.name; collapsed: true }
    Media.BarPlayer { id: player; compact: root.compact; onXChanged: blurRegion.changed() }
    Installs.SidebarCard {
      id: installsCard
      horizontal: true
      width: implicitWidth
      height: implicitHeight
      collapseProgress: root.compact ? 1 : 0
      onXChanged: blurRegion.changed()
    }
    Notifications.SidebarCard {
      id: notificationCard
      width: root.compact ? Theme.sidebarCardCollapsedWidth : Theme.sidebarCardExpandedWidth
      height: implicitHeight
      inlinePreviews: false
      collapseProgress: root.compact ? 1 : 0
      onXChanged: blurRegion.changed()
      onPanelRequested: { root.bar.dismissPanels(); Notifications.State.togglePanel(root.bar.screen.name); }
    }
    BottomControls {
      id: controls
      horizontal: true
      floating: true
      barCollapsed: root.compact
      wifiOpen: root.settingsPanels.wifi.opened
      bluetoothOpen: root.settingsPanels.bluetooth.opened
      vpnOpen: root.settingsPanels.vpn.opened
      soundOpen: root.settingsPanels.audio.opened
      settingsOpen: Settings.State.opened && Settings.State.outputName === root.bar.screen.name
      onWifiClicked: root.bar.togglePanel("wifi")
      onBluetoothClicked: root.bar.togglePanel("bluetooth")
      onVpnClicked: root.bar.togglePanel("vpn")
      onSoundClicked: root.bar.togglePanel("audio")
      onSettingsClicked: Settings.State.toggle(root.bar.screen.name)
      onCollapseClicked: root.bar.toggleRequested()
    }
  }
}
