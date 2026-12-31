pragma ComponentBehavior: Bound
import QtQuick
import ".." as Shell
import "../media" as Media
import "../minimap" as Minimap
import "../notifications" as Notifications

Loader {
  id: root
  required property string key
  required property var screen
  required property real collapseProgress
  required property bool previewFits
  signal popupRequested(string name)
  signal notificationsRequested
  signal revealRequested(Item item)

  // Without this, Escape can't cancel a minimap drag.
  focus: item?.focus ?? false

  onKeyChanged: {
    const builtIn = {minimap: minimap, media: media, notifications: notifications}[key];
    if (builtIn) sourceComponent = builtIn;
    else setSource("clocks/time/Time.qml", {collapseProgress: Qt.binding(() => root.collapseProgress)});
  }
  Connections {
    target: root.item
    ignoreUnknownSignals: true
    function onPopupRequested(name) { root.popupRequested(name); }
  }

  Component {
    id: minimap
    Minimap.Map {
      screen: root.screen
      collapseProgress: root.collapseProgress
      onFocusRequested: workspaceId => Shell.NiriMsg.focusWorkspace(workspaceId)
      onWindowRequested: windowId => Shell.NiriMsg.focusWindow(windowId)
      onAddRequested: workspaceId => Shell.NiriMsg.openLauncher(workspaceId)
      onRevealRequested: row => root.revealRequested(row)
    }
  }
  Component {
    id: media
    Media.Player { collapseProgress: root.collapseProgress }
  }
  Component {
    id: notifications
    Notifications.SidebarCard {
      collapseProgress: root.collapseProgress
      previewFits: root.previewFits
      onPanelRequested: root.notificationsRequested()
    }
  }
}
