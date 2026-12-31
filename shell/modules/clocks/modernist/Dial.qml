import QtQuick
import QtQuick.Effects
import ".." as Clocks

Item {
  id: root
  property var options
  property date now
  readonly property var paint: ({
    charcoal: {plate: "#1affffff", ink: "#ffffff", hand: "#0b0b0d", outline: "#f8f9fa", accent: "#ff1239"},
    porcelain: {plate: "#fcfafe", ink: "#161519", hand: "#ffffff", outline: "#121115", accent: "#ff1239"},
    linen: {plate: "#c0b4a5", ink: "#161519", hand: "#ffffff", outline: "#121115", accent: "#ff1239"},
    moss: {plate: "#803c4c29", ink: "#b6e382"},
    midnight: {plate: "#8025457e", ink: "#b4c7e8"},
    plum: {plate: "#80624189", ink: "#cba6f7"},
    gold: {plate: "#240b0b", ink: "#d3aa49"}
  })[options.color]
  width: 156; height: 156

  Rectangle {
    anchors.centerIn: parent
    width: 124; height: 124; radius: 62
    color: root.paint.plate
  }
  Image {
    id: marks
    visible: false
    source: `dial-${root.options.markings}.svg`
    sourceSize: Qt.size(312, 312)
    mipmap: true
  }
  MultiEffect {
    anchors.fill: parent
    source: marks
    colorization: 1; colorizationColor: root.paint.ink
  }
  Clocks.Hands {
    anchors.centerIn: parent
    now: root.now
    secondHand: root.options.secondHand
    ink: root.paint.ink
    fill: root.paint.hand ?? root.paint.ink
    outline: root.paint.outline ?? "#121115"
    accent: root.paint.accent ?? root.paint.ink
    hubFill: !secondHand && root.paint.hand === "#ffffff" ? "#ffffff" : "#111116"
  }
}
