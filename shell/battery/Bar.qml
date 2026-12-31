import QtQuick
import "." as Battery
import ".." as Shell

Item {
  id: root
  property real topCorners: 2
  property real bottomCorners: 8
  readonly property color ink: Battery.State.ink(Qt.alpha(Shell.Theme.sidebarForeground, area.containsMouse ? 1 : 0.7))
  signal clicked
  width: 156; height: 17

  Rectangle {
    x: 4
    width: 148; height: parent.height
    topLeftRadius: root.topCorners; topRightRadius: root.topCorners
    bottomLeftRadius: root.bottomCorners; bottomRightRadius: root.bottomCorners
    color: Battery.State.low ? Qt.alpha(Battery.State.lowColor, 0.08) : Qt.rgba(1, 1, 1, 0.08)
    visible: area.containsMouse
  }
  Rectangle {
    x: 12; y: 7
    width: 132; height: 2; radius: 1
    color: Battery.State.low ? Battery.State.lowColor : Shell.Theme.sidebarForeground
    opacity: 0.2
  }
  Rectangle {
    id: fill
    x: 12; y: 7
    width: 132 * Battery.State.percentage / 100; height: 2; radius: 1
    color: root.ink
  }
  Rectangle {
    x: Math.max(12, Math.min(144 - width, fill.x + fill.width - width)); y: 2
    width: badgeText.implicitWidth + 8; height: 13; radius: height / 2
    color: root.ink
    visible: area.containsMouse

    FontMetrics { id: badgeMetrics; font: badgeText.font }

    Text {
      id: badgeText
      x: 4
      y: (parent.height - badgeMetrics.capitalHeight) / 2 + badgeMetrics.capitalHeight - baselineOffset
      text: Battery.State.level + "%"
      color: "#1D1D1D"
      font.family: Shell.Theme.fontFamily
      font.styleName: "Bold"
      font.pixelSize: 11
    }
  }
  MouseArea {
    id: area
    x: 4
    width: 148; height: parent.height
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
    Accessible.role: Accessible.Button
    Accessible.name: "Open battery"
    Accessible.description: Battery.State.description
    Accessible.onPressAction: root.clicked()
  }
}
