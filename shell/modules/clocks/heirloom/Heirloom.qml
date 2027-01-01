import QtQuick
import qs.battery as Battery
import qs.calendar as Calendar
import "Palettes.js" as Palettes

Calendar.Clock {
  id: root
  readonly property var paint: Palettes.palettes[options.color]
  readonly property bool darkDial: options.color === "damson"
  readonly property color batteryBar: darkDial ? paint.ink : paint.dial
  faceHeight: battery ? 180 : options.style === "bird" ? 164 : 160
  compactInk: paint.light
  batteryInk: paint.light
  badge: Art { width: 20; height: 15; source: `badge-${root.options.style}.svg`; ink: root.paint.light }
  face: Item {
    Image {
      x: 8; y: 5.5; width: 140; height: 146
      visible: root.battery && hover.hovered
      source: "hover.svg"
      sourceSize: Qt.size(280, 292)
    }
    Item {
      width: 156; height: 140
      HoverHandler { id: hover }
    }
    Rectangle {
      visible: root.battery && pill.containsMouse
      anchors.fill: pill
      radius: height / 2
      color: Battery.State.low ? Qt.alpha(Battery.State.lowColor, 0.08) : "#14ffffff"
    }
    Rectangle {
      visible: root.battery
      x: 13.5; y: 146; width: 129; height: 24; radius: 12
      color: root.darkDial ? root.paint.dial : root.paint.ink
      border { width: root.darkDial ? 0 : 1; color: root.paint.dial }
      Rectangle {
        x: 10; y: 10; width: 109; height: 4; radius: 2
        color: Qt.alpha(root.batteryBar, 0.2)
      }
      Rectangle {
        x: 10; y: 10; width: 109 * Battery.State.percentage / 100; height: 4; radius: 2
        color: Battery.State.ink(root.batteryBar)
      }
    }
    MouseArea {
      id: pill
      visible: root.battery
      x: 7; y: 140.5; width: 142; height: 35
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.popupRequested("battery")
      Accessible.role: Accessible.Button
      Accessible.name: "Open battery"
      Accessible.description: Battery.State.description
      Accessible.onPressAction: root.popupRequested("battery")
    }
    Dial { y: 4; options: root.options; now: root.previewTime; time: root.time; period: root.period }
  }
}
