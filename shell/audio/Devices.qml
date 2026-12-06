pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "." as Audio
import ".."

Item {
  id: root

  property var stackController
  property bool interactive: true
  property string selectedTab: "output"

  readonly property var devices: selectedTab === "output"
      ? Audio.State.outputDevices : Audio.State.inputDevices
  readonly property int deviceCount: devices.length
  readonly property int visibleDeviceRows: Math.max(1,
      Math.min(4, deviceCount))
  readonly property real selectedVolume: selectedTab === "output"
      ? Audio.State.outputVolume : Audio.State.inputVolume
  readonly property bool selectedAudioAvailable: selectedTab === "output"
      ? Audio.State.hasOutput : Audio.State.hasInput

  readonly property real headerDividerY: 97

  implicitWidth: PanelStyle.width
  implicitHeight: 114 + visibleDeviceRows * PanelStyle.audioRowHeight

  Behavior on implicitHeight {
    NumberAnimation {
      duration: 350
      easing.type: Easing.Bezier
      easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
    }
  }

  PanelBackground {
    anchors.fill: parent
    stacked: true

    Repeater {
      model: [
        {tab: "output", label: "Output", x: 16, width: 75, labelX: 3.5, labelWidth: 65},
        {tab: "input", label: "Input", x: 91, width: 65, labelX: 5.5, labelWidth: 49}
      ]
      delegate: MouseArea {
        id: tabButton
        required property var modelData
        x: modelData.x
        y: 12
        width: modelData.width
        height: 40
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.selectedTab = modelData.tab

        Text {
          x: tabButton.modelData.labelX
          y: 4
          width: tabButton.modelData.labelWidth
          height: 32
          text: tabButton.modelData.label
          color: Theme.colors.text
          opacity: root.selectedTab === tabButton.modelData.tab ? 1
              : tabButton.containsMouse ? 0.6 : 0.3
          font.family: Theme.titleFontFamily
          font.weight: Font.Normal
          font.pixelSize: 20
          verticalAlignment: Text.AlignVCenter
          Behavior on opacity { HoverAnimation {} }
        }
      }
    }

    IconButton {
      x: 264
      y: 18
      width: 32
      height: 32
      rotation: -90
      iconSource: Qt.resolvedUrl("../assets/audio/mixer.svg")
      iconWidth: 18
      iconHeight: 16.5
      restingOpacity: 0.7
      onClicked: root.stackController.push("mixer", null)
    }

    Slider {
      id: volumeSlider
      x: 20
      y: 55
      width: PanelStyle.fieldWidth
      height: 32
      externalValue: root.selectedVolume
      muted: root.selectedTab === "output" && Audio.State.outputMuted
      trackColor: PanelStyle.drawerSliderTrack
      interactive: root.interactive && root.selectedAudioAvailable
      wheelEnabled: true
      stepSize: 0.01
      onMoved: {
        if (root.selectedTab === "output")
          Audio.State.setOutputVolume(volumeSlider.value);
        else
          Audio.State.setInputVolume(volumeSlider.value);
      }
    }

    ListView {
      id: deviceList
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      ScrollWheel { view: deviceList }
      x: 8
      y: 98
      width: PanelStyle.rowWidth
      height: parent.height - y
      interactive: root.deviceCount > 4
      model: ScriptModel { values: root.devices }
      topMargin: 8
      bottomMargin: 8

      delegate: DeviceRow {
        required property var modelData
        width: deviceList.width
        device: modelData
        interactive: root.interactive
        selected: root.selectedTab === "output"
            ? !!Audio.State.sink
                && Number(Audio.State.sink.id) === Number(modelData.id)
            : !!Audio.State.source
                && Number(Audio.State.source.id) === Number(modelData.id)
        onClicked: {
          if (root.selectedTab === "output")
            Audio.State.setOutputDevice(modelData);
          else
            Audio.State.setInputDevice(modelData);
        }
      }

    }

    Text {
      x: 20
      y: 114
      width: 276
      height: 24
      visible: root.deviceCount === 0
      text: root.selectedTab === "output"
          ? "No output devices" : "No input devices"
      color: Theme.colors.text
      opacity: 0.5
      font.family: Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 13
      verticalAlignment: Text.AlignVCenter
    }

    ScrollShade { view: deviceList; x: 0; y: 98; z: 3; width: parent.width; easingType: Easing.OutCubic }
  }
}
