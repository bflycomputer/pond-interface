pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../.." as Shell

ListView {
  id: root
  required property var items
  required property string folder
  required property string current
  property int hovered: -1
  readonly property int chosen: items.findIndex(item => item.value === current)
  readonly property bool overflows: contentWidth + leftMargin + rightMargin > width
  signal selected(string value)
  width: 400; height: 78
  orientation: ListView.Horizontal
  spacing: 8
  leftMargin: 32; rightMargin: 32
  boundsBehavior: Flickable.StopAtBounds
  interactive: overflows
  activeFocusOnTab: true
  Keys.onLeftPressed: if (chosen > 0) selected(items[chosen - 1].value)
  Keys.onRightPressed: if (chosen < items.length - 1) selected(items[chosen + 1].value)
  onChosenChanged: reveal()
  Component.onCompleted: reveal()
  model: items

  function reveal() {
    const left = chosen * 86;
    slide.to = Math.max(left + 78 + rightMargin - width, Math.min(contentX, left - leftMargin));
    slide.restart();
  }
  NumberAnimation { id: slide; target: root; property: "contentX"; duration: 180; easing.type: Easing.OutCubic }

  delegate: Rectangle {
    id: tile
    required property var modelData
    required property int index
    readonly property bool selected: index === root.chosen
    readonly property bool highlighted: mouse.containsMouse || selected && root.activeFocus
    width: 78; height: 78; radius: 16
    color: highlighted ? Shell.PanelStyle.controlHover : Shell.PanelStyle.controlFill
    border.width: selected || highlighted ? 1 : 0
    border.color: selected ? Shell.PanelStyle.accent : "#1affffff"
    Accessible.role: Accessible.RadioButton
    Accessible.name: modelData.label
    Accessible.checked: selected
    Accessible.onPressAction: root.selected(modelData.value)
    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Image {
      anchors.centerIn: parent
      visible: !!tile.modelData.icon
      sourceSize: Qt.size(46, 46)
      source: tile.modelData.icon ? root.folder + tile.modelData.icon : ""
    }
    Rectangle {
      anchors.centerIn: parent
      visible: !!tile.modelData.colors
      width: 36; height: 36; radius: 18
      gradient: Gradient {
        GradientStop { position: 0.499; color: tile.modelData.colors?.[0] ?? "transparent" }
        GradientStop { position: 0.5; color: tile.modelData.colors?.[1] ?? "transparent" }
      }
    }
    Rectangle {
      anchors.centerIn: parent
      width: 46; height: 46; radius: 23
      color: "transparent"
      border { width: 1; color: tile.selected ? Shell.PanelStyle.accent : "#33f8f9f9" }
    }
    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.selected(tile.modelData.value)
      onContainsMouseChanged: {
        if (containsMouse) root.hovered = tile.index;
        else if (root.hovered === tile.index) root.hovered = -1;
      }
    }
  }

  Text {
    parent: root.parent
    x: 336 - width; y: -28
    text: (root.items[root.hovered] ?? root.items[root.chosen]).label
    color: root.hovered < 0 || root.hovered === root.chosen ? Shell.Theme.colors.text : Shell.PanelStyle.accent
    font.family: Shell.Theme.fontFamily; font.pixelSize: 15
  }

  layer.enabled: overflows
  layer.effect: MultiEffect {
    maskEnabled: true
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1
    maskSource: ShaderEffectSource {
      sourceItem: Rectangle {
        width: root.width; height: root.height
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: root.atXBeginning ? "black" : "transparent" }
          GradientStop { position: 0.08; color: "black" }
          GradientStop { position: 0.92; color: "black" }
          GradientStop { position: 1; color: root.atXEnd ? "black" : "#66000000" }
        }
      }
    }
  }
}
