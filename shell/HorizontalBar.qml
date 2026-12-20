import QtQuick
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
  readonly property var blurRegions: [clock.blurRegion, map.blurRegion, player.blurRegion,
    installsCard.blurRegion, notificationCard.blurRegion, controls.blurRegion]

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
      maximumWidth: root.width - clock.width - endRow.width - 2 * Theme.sidebarCardGap
      onWidthChanged: blurRegion.changed()
      onFocusRequested: workspaceId => NiriMsg.focusWorkspace(workspaceId)
      onWindowRequested: windowId => NiriMsg.focusWindow(windowId)
      onAddRequested: workspaceId => NiriMsg.openLauncher(workspaceId)
    }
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
      soundOpen: root.settingsPanels.audio.opened
      settingsOpen: Settings.State.opened && Settings.State.outputName === root.bar.screen.name
      onWifiClicked: root.bar.togglePanel("wifi")
      onSoundClicked: root.bar.togglePanel("audio")
      onSettingsClicked: Settings.State.toggle(root.bar.screen.name)
      onCollapseClicked: root.bar.toggleRequested()
    }
  }
}
