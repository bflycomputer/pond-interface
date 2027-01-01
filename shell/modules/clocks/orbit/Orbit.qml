import QtQuick
import qs.calendar as Calendar
import ".." as Clocks
import "../iris" as Iris

Calendar.Clock {
  id: root
  readonly property real seconds: previewTime.getHours() * 3600 + previewTime.getMinutes() * 60 + previewTime.getSeconds()
  showsSeconds: true
  badge: Iris.Ring { width: 20; color: "glacier"; hole: 0 }
  face: Item {
    width: 156; height: 156
    Image {
      source: "dial-orbit.svg"
      sourceSize: Qt.size(312, 312)
      width: 156; height: 156
    }
    Rectangle { anchors.centerIn: parent; width: 60; height: 60; radius: 30 }
    Clocks.CenterTime { anchors.centerIn: parent; time: root.time; period: root.period; ink: "#101012" }
    Item {
      anchors.fill: parent
      rotation: root.seconds / 10
      Rectangle { x: 70.5; y: 26.5; width: 15; height: 15; radius: 7.5; color: "#cba6f7" }
    }
    Item {
      anchors.fill: parent
      rotation: root.seconds / 120
      Rectangle { x: 73.5; y: 29.5; width: 9; height: 9; radius: 4.5; color: "#cbe25b"; border.color: "#111111" }
    }
  }
}
