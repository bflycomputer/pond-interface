import QtQuick

Item {
  id: root

  property bool shown: false
  property alias text: label.text

  z: 3
  width: Math.max(26, label.implicitWidth + 4)
  height: 22
  visible: opacity > 0.001
  opacity: shown ? 1 : 0

  Behavior on opacity {
    NumberAnimation {
      duration: PanelStyle.controlDuration
      easing.type: Easing.OutCubic
    }
  }

  Shadow {
    anchors.fill: parent
    cornerRadius: 4
    shadows: PanelStyle.controlShadows
  }

  Rectangle {
    anchors.fill: parent
    radius: 4
    color: PanelStyle.sliderFill

    Text {
      id: label
      anchors.centerIn: parent
      anchors.verticalCenterOffset: 1
      color: "black"
      font.family: Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
    }
  }
}
