import QtQuick
import "." as Vpn
import ".."

// A VPN profile: click or toggle to connect, the gear opens its settings.
Item {
  id: root
  property var connection: ({})
  property bool interactive: true
  readonly property string pendingAction: Vpn.State.pending[connection.uuid] ?? ""
  readonly property bool busy: pendingAction !== ""
  readonly property bool on: busy ? pendingAction === "up" : !!connection.active
  implicitWidth: PanelStyle.rowWidth
  implicitHeight: PanelStyle.rowHeight

  Rectangle {
    anchors.fill: parent
    radius: PanelStyle.rowRadius
    color: hover.hovered ? PanelStyle.drawerRowHover : "transparent"
  }
  MouseArea {
    anchors.fill: parent
    enabled: root.interactive && !root.busy
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton) Vpn.State.openEditor(root.connection);
      else Vpn.State.setActive(root.connection, !root.connection.active);
    }
  }
  Image {
    x: 12; y: 12; width: 20; height: 20
    source: Qt.resolvedUrl(root.connection.active ? "../assets/vpn/on.svg" : "../assets/vpn/off.svg")
    sourceSize: Qt.size(40, 40)
    opacity: root.connection.active ? 1 : 0.6
  }
  Column {
    x: 40
    width: settingsButton.x - 4 - x
    anchors.verticalCenter: parent.verticalCenter
    Text {
      width: parent.width
      elide: Text.ElideRight
      text: String(root.connection.name || "")
      color: Theme.colors.text
      font.family: Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 13
    }
    Text {
      width: parent.width
      elide: Text.ElideRight
      text: root.pendingAction === "up" ? "Connecting…"
          : root.pendingAction === "down" ? "Disconnecting…"
          : root.connection.state === "activating" ? "Connecting…"
          : root.connection.active ? root.connection.kind + " · Connected"
          : root.connection.kind
      color: Theme.colors.text
      opacity: 0.5
      font.family: Theme.fontFamily
      font.pixelSize: 11
    }
  }
  IconButton {
    id: settingsButton
    x: toggle.x - width - 6
    anchors.verticalCenter: parent.verticalCenter
    width: 32
    height: 32
    enabled: root.interactive
    iconSource: Qt.resolvedUrl("../assets/settings.svg")
    iconWidth: 13.6667
    iconHeight: 11.9167
    Accessible.role: Accessible.Button
    Accessible.name: "Settings for " + (root.connection.name || "VPN")
    onClicked: Vpn.State.openEditor(root.connection)
    Rectangle {
      anchors.fill: parent
      z: -1
      radius: 10
      color: settingsButton.hovered ? PanelStyle.controlHover : Qt.alpha(PanelStyle.controlHover, 0)
    }
  }
  Toggle {
    id: toggle
    x: parent.width - width - 8
    anchors.verticalCenter: parent.verticalCenter
    trackAlpha: PanelStyle.drawerToggleAlpha
    checked: root.on
    busy: root.busy
    enabled: root.interactive && !root.busy
    onToggled: value => Vpn.State.setActive(root.connection, value)
  }
  HoverHandler { id: hover; enabled: root.interactive }
}
