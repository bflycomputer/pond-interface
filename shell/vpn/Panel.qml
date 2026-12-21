import QtQuick
import "." as Vpn
import ".." as Shell

Shell.CardStack {
  id: root
  pageComponents: ({drawer: drawerComponent})
  onPanelOpened: Vpn.State.panelOpen = true
  onPanelClosed: Vpn.State.panelOpen = false
  Component { id: drawerComponent; Vpn.Connections {} }
}
