pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import Quickshell
import Quickshell.Services.Pipewire
import "." as Audio
import ".."

Item {
  id: root

  property var app: null

  readonly property int offset: Math.round(slider.value * 100) - 100
  readonly property real handleCenterY: slider.y + slider.topPadding
      + slider.visualPosition * slider.availableHeight
  readonly property bool handleHovered: pointer.hovered
      && Math.abs(slider.y + pointer.point.position.y - handleCenterY) <= 13
  readonly property bool handleActive: !!app && (handleHovered || slider.pressed)
  readonly property bool live: {
    for (let i = 0; i < monitors.count; i++) {
      if (monitors.objectAt(i)?.live)
        return true;
    }
    return false;
  }
  readonly property var links: Pipewire.linkGroups.values.filter(group =>
      root.app && root.app.nodes.includes(group.source))

  implicitWidth: 26
  implicitHeight: 236

  PwObjectTracker { objects: root.links }

  Instantiator {
    id: monitors
    model: ScriptModel { values: root.app ? root.app.nodes : [] }
    delegate: PwNodePeakMonitor {
      required property var modelData
      readonly property bool measurable: !modelData.audio.channels.includes(PwAudioChannel.Unknown)
      readonly property bool live: measurable ? peak > 0.1 : root.links.some(group =>
          group.source === modelData && group.state === PwLinkState.Active)
      node: modelData
      enabled: measurable
    }
  }

  Rectangle {
    x: 7
    width: 12
    height: 12
    radius: 6
    color: root.live ? "#CBE25B" : "transparent"
    border.width: root.live ? 0 : 1
    border.color: Qt.alpha(Theme.colors.text, 0.2)
  }

  Rectangle {
    x: 7
    y: 24
    width: 12
    height: 180
    radius: 6
    color: "transparent"
    border.width: 1
    border.color: Qt.alpha(Theme.colors.text, 0.2)
  }

  Rectangle {
    x: 9
    y: Math.min(114, root.handleCenterY)
    width: 8
    height: Math.abs(root.handleCenterY - 114)
    visible: !!root.app
    color: Qt.alpha(PanelStyle.sliderFill, 0.5)
  }

  T.Slider {
    id: slider
    y: 24
    width: 26
    height: 180
    orientation: Qt.Vertical
    from: 0
    to: 2
    topPadding: 13
    bottomPadding: 13
    visible: !!root.app
    focusPolicy: Qt.NoFocus
    wheelEnabled: true
    stepSize: 0.01
    handle: Item { width: 0; height: 0 }
    Binding on value {
      value: root.app ? root.app.nodes[0].audio.volume : 1
      when: !slider.pressed
      restoreMode: Binding.RestoreNone
    }
    onMoved: {
      if (slider.pressed && Math.abs(root.offset) <= 1)
        slider.value = 1;
      Audio.State.setAppVolume(root.app, slider.value);
    }

    HoverHandler {
      id: pointer
      cursorShape: slider.pressed ? Qt.ClosedHandCursor
          : root.handleHovered ? Qt.OpenHandCursor : Qt.PointingHandCursor
    }
  }

  Rectangle {
    id: handle
    x: 13 - width / 2
    y: root.handleCenterY - height / 2
    width: slider.pressed ? 20 : 26
    height: width
    radius: width / 2
    visible: !!root.app
    color: slider.pressed ? PanelStyle.accent : PanelStyle.sliderFill
    border.width: 1
    border.color: root.handleHovered && !slider.pressed ? PanelStyle.accent : PanelStyle.border

    Behavior on width {
      NumberAnimation {
        duration: PanelStyle.controlDuration
        easing.type: Easing.OutCubic
      }
    }

    Text {
      anchors.centerIn: parent
      anchors.verticalCenterOffset: 1
      visible: root.offset !== 0 && !root.handleActive
      text: Math.abs(root.offset)
      color: PanelStyle.surface
      font.family: Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 13
    }
  }

  Text {
    anchors.right: handle.left
    anchors.rightMargin: 4
    anchors.verticalCenter: handle.verticalCenter
    visible: handle.visible && root.offset !== 0 && !root.handleActive
    text: root.offset > 0 ? "+" : "-"
    color: Theme.colors.text
    font.family: Theme.fontFamily
    font.weight: Font.Medium
    font.pixelSize: 15
  }

  SliderBubble {
    x: 13 - width / 2
    y: root.handleCenterY - 37
    shown: root.handleActive
    text: (root.offset > 0 ? "+" : "") + root.offset
  }

  Image {
    x: 3
    y: 216
    width: 20
    height: 20
    visible: !!root.app
    source: root.app ? root.app.icon : ""
    sourceSize: Qt.size(40, 40)
  }

  Rectangle {
    x: 3
    y: 216
    width: 20
    height: 20
    radius: 10
    visible: !root.app
    color: "transparent"
    border.width: 1
    border.color: Qt.alpha(Theme.colors.text, 0.2)
  }
}
