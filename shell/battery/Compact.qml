import QtQuick
import "." as Battery
import ".." as Shell

Rectangle {
  id: root
  property color ink: Shell.Theme.colors.text
  signal clicked
  width: 32; height: 32; radius: 8
  color: Battery.State.low ? Qt.alpha(Battery.State.lowColor, 0.1) : "transparent"

  Battery.Indicator {
    x: 8; y: 8
    percentage: Battery.State.percentage
    charging: Battery.State.charging
    color: Battery.State.ink(root.ink)
  }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
    Accessible.role: Accessible.Button
    Accessible.name: "Open battery"
    Accessible.description: Battery.State.description
    Accessible.onPressAction: root.clicked()
  }
}
