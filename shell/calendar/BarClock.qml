import QtQuick
import Quickshell
import ".." as Shell
import "../battery" as Battery
import "../settings/system" as System

// One-line clock for the top and bottom sidebar.
Shell.Card {
  id: root
  signal clicked
  signal batteryClicked
  implicitWidth: row.width + (Battery.State.present ? 40 : 32)
  implicitHeight: Shell.Placement.barHeight
  Accessible.role: Accessible.Button
  Accessible.name: "Open calendar"
  Accessible.onPressAction: clicked()

  SystemClock { id: clock; precision: SystemClock.Minutes }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
  Row {
    id: row
    x: 16
    height: parent.height
    spacing: 10
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: System.DateTime.time(clock.date)
      color: Shell.Theme.sidebarForeground
      font { family: Shell.Theme.fontFamily; pixelSize: 15; weight: Font.Medium }
    }
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: 1; height: 16
      color: Shell.Theme.sidebarDivider
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Qt.formatDateTime(clock.date, "ddd d")
      color: Shell.Theme.sidebarForeground
      opacity: 0.7
      font { family: Shell.Theme.fontFamily; pixelSize: 13 }
    }
    Rectangle {
      visible: Battery.State.present
      anchors.verticalCenter: parent.verticalCenter
      width: 32; height: 32; radius: 8
      color: Battery.State.low ? Qt.alpha(Battery.State.lowColor, 0.1)
          : batteryArea.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
      Battery.Indicator {
        anchors.centerIn: parent
        percentage: Battery.State.percentage
        charging: Battery.State.charging
        color: Battery.State.charging ? "#CBE25B" : Battery.State.low ? Battery.State.lowColor
            : Shell.Theme.colors.text
      }
      MouseArea {
        id: batteryArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.batteryClicked()
        Accessible.role: Accessible.Button
        Accessible.name: "Open battery"
        Accessible.description: Battery.State.description
        Accessible.onPressAction: root.batteryClicked()
      }
    }
  }
}
