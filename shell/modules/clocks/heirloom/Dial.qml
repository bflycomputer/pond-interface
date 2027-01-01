import QtQuick
import "Palettes.js" as Palettes

Item {
  id: root
  property var options
  property date now
  property string time
  property string period
  readonly property var paint: Palettes.palettes[options.color]
  readonly property string animal: options.style === "bird" ? "bird" : "rabbit"
  width: 156; height: 156

  Art { source: "dial-frame.svg"; ink: root.paint.ink }
  Art { source: "dial-frame-lines.svg"; ink: root.paint.dial }
  Digits { capCenter: 63; text: root.time.split(":")[0].padStart(2, "0") }
  Digits { capCenter: 92; text: root.time.split(":")[1] }
  Caption { x: 39.93 - width / 2; capTop: 74; text: ["ja", "fe", "mr", "ap", "my", "jn", "jl", "au", "se", "oc", "nv", "de"][root.now.getMonth()] }
  Caption { x: 123.69 - width; capTop: 74; text: root.now.getDate() }
  Caption { x: 78 - width / 2; capTop: 24.25; text: root.period.toLowerCase() }
  Art { source: `dial-${root.animal}.svg`; ink: root.paint.ink }
  Art { source: `dial-${root.animal}-lines.svg`; ink: root.paint.dial }

  component Digits: Text {
    id: digits
    required property real capCenter
    x: 77.75 - width / 2; y: capCenter + digitMetrics.capitalHeight / 2 - baselineOffset
    color: root.paint.text
    font.family: "Newsreader"; font.pixelSize: 36; font.letterSpacing: -1.44
    font.variableAxes: ({opsz: 36})
    FontMetrics { id: digitMetrics; font: digits.font }
  }
  component Caption: Text {
    id: caption
    required property real capTop
    y: capTop + captionMetrics.capitalHeight - baselineOffset
    color: root.paint.text
    font.family: "Newsreader"; font.italic: true; font.pixelSize: 12
    font.variableAxes: ({opsz: 12})
    FontMetrics { id: captionMetrics; font: caption.font }
  }
}
