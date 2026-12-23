pragma ComponentBehavior: Bound
import QtQuick
import "." as Vpn
import ".."

DeviceList {
  id: root
  title: "VPN"
  viewportHeight: Math.min(306, listTop + Math.max(1, devices.length) * PanelStyle.rowHeight
      + PanelStyle.rowHeight + 12)
  devices: Vpn.State.connections
  deviceKey: "uuid"
  emptyText: "No VPNs yet. Add a WireGuard or VPN connection in the network editor."
  message: Vpn.State.errorText
  deviceDelegate: Component { Vpn.Row {
    required property var modelData
    width: PanelStyle.rowWidth
    connection: modelData
    interactive: root.interactive
  } }
  footer: Component { Item {
    width: PanelStyle.rowWidth
    height: PanelStyle.rowHeight

    Rectangle {
      anchors.fill: parent
      radius: PanelStyle.rowRadius
      color: editPointer.containsMouse ? PanelStyle.drawerRowHover
          : Qt.alpha(PanelStyle.drawerRowHover, 0)
      Behavior on color { ColorAnimation { duration: PanelStyle.controlDuration } }
    }
    Row {
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      spacing: 12
      opacity: 0.5
      Image {
        width: 20
        height: 20
        source: Qt.resolvedUrl("../assets/wifi/add.svg")
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "Add or edit connections"
        color: Theme.colors.text
        font.family: Theme.fontFamily
        font.weight: Font.Medium
        font.pixelSize: 15
      }
    }
    MouseArea {
      id: editPointer
      anchors.fill: parent
      enabled: root.interactive
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        Vpn.State.openEditor(null);
        root.stackController.closeAll();
      }
    }
  } }
}
