pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "." as Customization
import ".." as Settings
import "../../modules" as Modules
import "../.." as Shell

Settings.Modal {
  id: root
  readonly property var order: Modules.State.order
  readonly property int pitch: 58
  property string dragging: ""
  property real dragY: 0
  property string raised: ""
  property real lift: dragging ? 1 : 0
  Behavior on lift { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
  implicitWidth: 484
  title: "Customize sidebar"
  titleX: 42
  bodyTop: 110
  footerHeight: 82
  contentHeight: list.y + order.length * pitch
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: {
    if (dragging) drop();
    Settings.State.back();
  }

  function pick(key) {
    dragY = order.indexOf(key) * pitch;
    raised = key;
    dragging = key;
  }
  function drag(y) {
    dragY = Math.max(0, Math.min(y, (order.length - 1) * pitch));
    Modules.State.move(order.indexOf(dragging), Math.round(dragY / pitch));
  }
  function drop() {
    dragging = "";
    Modules.State.save();
  }
  function open(key) {
    if (!Modules.State.installed[key]) return;
    Modules.State.editing = key;
    Settings.State.openPage("module");
  }

  Item {
    id: list
    x: 32; y: 8
    width: root.width - 64

    Rectangle {
      x: -4; y: root.order.indexOf(root.raised) * root.pitch - 4
      width: parent.width + 8; height: 58; radius: 16
      opacity: Math.pow(root.lift, 3)
      color: "#101011"
    }
    Repeater {
      model: ScriptModel { values: root.order }
      Item {
        id: row
        required property string modelData
        required property int index
        readonly property bool lifted: root.dragging === modelData
        readonly property real lift: root.raised === modelData ? root.lift : 0
        readonly property var module: Modules.State.installed[modelData]
        y: lifted ? root.dragY : index * root.pitch
        z: lifted || settle.running ? 1 : 0
        width: list.width; height: 50
        activeFocusOnTab: true
        Accessible.role: module ? Accessible.Button : Accessible.ListItem
        Accessible.name: `${index + 1}, ${title.text}`
        Accessible.description: "Use Alt and the up or down arrow to move it."
        Accessible.onPressAction: root.open(modelData)
        Keys.onReturnPressed: root.open(modelData)
        Keys.onSpacePressed: root.open(modelData)
        Keys.onPressed: event => {
          const to = index + (event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0);
          if (!(event.modifiers & Qt.AltModifier) || to === index || !root.order[to]) return;
          event.accepted = true;
          Modules.State.move(index, to);
          Modules.State.save();
        }
        Behavior on y {
          enabled: !row.lifted
          NumberAnimation { id: settle; duration: 160; easing { type: Easing.BezierSpline; bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
        }

        Rectangle {
          anchors.fill: parent
          radius: 12
          color: row.lifted || root.dragging === "" && (mouse.containsMouse || row.activeFocus)
              ? Shell.PanelStyle.controlHover : Shell.PanelStyle.controlFill
          Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
        Shell.Shadow {
          anchors.fill: parent; z: -1
          opacity: Math.pow(row.lift, 3)
          cornerRadius: 12
          shadows: [{x: 0, y: 12, blur: 25, alpha: 0.4}, {x: 0, y: 3, blur: 7, alpha: 0.27}]
        }
        Rectangle {
          anchors { fill: parent; margins: -2 }
          opacity: row.lift
          radius: 14; color: "#404043"
        }
        Customization.Number {
          x: 12; anchors.verticalCenter: parent.verticalCenter
          number: row.index + 1
        }
        Text {
          id: title
          x: 52; width: summary.x - 60; anchors.verticalCenter: parent.verticalCenter
          text: Modules.State.title(row.modelData)
          elide: Text.ElideRight
          color: Shell.Theme.colors.text
          font.family: Shell.Theme.fontFamily; font.pixelSize: 15; font.weight: Font.Medium
        }
        Text {
          id: summary
          anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
          visible: !!row.module
          text: Modules.State.summary(row.modelData)
          color: Shell.Theme.colors.text; opacity: 0.7
          font.family: Shell.Theme.fontFamily; font.pixelSize: 15
        }
        Image {
          anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
          width: 16; height: 16
          visible: !!row.module
          source: Qt.resolvedUrl("../../assets/appearance/chevron.svg")
          rotation: -90
        }
        MouseArea {
          id: mouse
          property real pressY
          anchors.fill: parent
          hoverEnabled: true
          preventStealing: true
          pressAndHoldInterval: 205
          cursorShape: row.lifted ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          onPressed: event => pressY = event.y
          onPressAndHold: if (!row.lifted) root.pick(row.modelData)
          onPositionChanged: event => {
            if (!pressed) return;
            if (!row.lifted && Math.abs(event.y - pressY) >= 5) {
              pressY = event.y;
              root.pick(row.modelData);
            }
            if (row.lifted) root.drag(mapToItem(list, 0, event.y).y - pressY);
          }
          onReleased: if (row.lifted) root.drop(); else if (containsMouse) root.open(row.modelData)
          onCanceled: if (row.lifted) root.drop()
        }
      }
    }
  }

  overlay: [
    Text {
      x: 42; y: 68
      text: "Drag to reorder. Select a row with options to edit it."
      color: Shell.Theme.colors.text; opacity: 0.5
      font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
    },
    Customization.Button {
      id: add
      x: 32; y: root.height - 82
      width: root.width - 64; height: 50; radius: 12
      color: "transparent"
      border { width: 1; color: "#12ffffff" }
      Accessible.name: "Add module"
      onClicked: Settings.State.openPage("modules")
      Item {
        x: caption.x - 31; anchors.verticalCenter: parent.verticalCenter
        width: 23; height: 23
        Rectangle { anchors.centerIn: parent; width: 12; height: 2; color: add.ink }
        Rectangle { anchors.centerIn: parent; width: 2; height: 12; color: add.ink }
      }
      Text {
        id: caption
        anchors { centerIn: parent; horizontalCenterOffset: 12.5 }
        text: "Add module"
        color: add.ink
        font.family: Shell.Theme.fontFamily; font.pixelSize: 15; font.weight: Font.Medium
      }
    }
  ]
}
