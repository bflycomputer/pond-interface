import QtQuick

Item {
  id: root
  property date now
  property bool secondHand: true
  property real minuteLength: 46
  property color ink
  property color fill
  property color outline
  property color accent
  property color hubFill
  readonly property real seconds: now.getHours() * 3600 + now.getMinutes() * 60 + now.getSeconds()
  width: 124; height: 124

  Hand { rotation: root.seconds / 120; length: 34; thickness: 6.1 }
  Hand { rotation: root.seconds / 10; length: root.minuteLength; thickness: 5.7 }
  Item {
    anchors.fill: parent
    visible: root.secondHand
    rotation: root.now.getSeconds() * 6
    Rectangle {
      x: 61; y: 2; width: 2; height: 72
      antialiasing: true
      color: root.accent
    }
  }
  Rectangle {
    anchors { centerIn: parent; alignWhenCentered: false }
    width: 10.2; height: 10.2; radius: 5.1
    antialiasing: true
    color: root.secondHand ? root.accent : root.ink
    Rectangle {
      anchors { centerIn: parent; alignWhenCentered: false }
      width: 6.2; height: 6.2; radius: 3.1
      antialiasing: true
      color: root.hubFill
    }
  }

  component Hand: Item {
    id: hand
    required property real length
    required property real thickness
    anchors.fill: parent
    Rectangle {
      x: 61; y: 48; width: 2; height: 14
      antialiasing: true
      color: root.ink
    }
    Rectangle {
      x: 62 - width / 2; y: 61.6 - hand.length
      width: hand.thickness + 0.8; height: hand.length - 9.2
      radius: width / 2
      antialiasing: true
      color: root.outline
      Rectangle {
        anchors { fill: parent; margins: 0.8 }
        radius: width / 2
        antialiasing: true
        color: root.fill
      }
    }
  }
}
