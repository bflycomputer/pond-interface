import QtQuick
import ".." as Clocks

Item {
  id: root
  property var options
  property date now
  property string time
  property string period
  readonly property bool digital: options.style === "digital"
  width: 156; height: 156

  Ring { anchors.centerIn: parent; color: root.options.color }
  Image {
    source: "dial-dots.svg"
    sourceSize: Qt.size(312, 312)
    mipmap: true
    width: 156; height: 156
  }
  Clocks.Hands {
    anchors.centerIn: parent
    visible: !root.digital
    now: root.now
    secondHand: root.options.secondHand
    minuteLength: 48
    ink: "white"; fill: "#0b0b0d"; outline: "#f8f9fa"; accent: "#ff1239"; hubFill: "#111116"
  }
  Clocks.CenterTime {
    anchors.centerIn: parent
    visible: root.digital
    time: root.time; period: root.period
  }
  Item {
    anchors.fill: parent
    visible: root.digital && root.options.secondHand
    rotation: root.now.getSeconds() * 6
    Rectangle {
      x: 75.25; y: 29.7; width: 5.5; height: 11.6; radius: 2.75
      antialiasing: true
      border { width: 0.6; pixelAligned: false; color: "#101015" }
    }
  }
}
