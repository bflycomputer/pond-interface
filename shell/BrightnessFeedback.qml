import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "settings/appearance" as Appearance
import "audio" as Audio

Item {
  id: root
  required property var screen
  required property real collapseProgress
  required property real expandedBottomMargin
  property real value: 0
  property string kind: "Brightness"
  property bool showing: false
  readonly property string label: kind === "Microphone"
      ? (Audio.State.inputMuted ? "Microphone muted" : "Microphone on")
      : kind + " " + Math.round(value * 100) + "%"
  readonly property bool collapsed: collapseProgress >= 0.56
  width: 132
  height: 32
  visible: showing && !collapsed

  Connections {
    target: Appearance.State
    function onKeyboardBrightnessChanged(outputName, value) {
      if (Displays.sidebarFor(outputName) !== root.screen.name) return;
      root.value = value;
      root.kind = "Brightness";
      root.showing = true;
      dismissTimer.restart();
    }
  }
  Connections {
    target: Audio.State
    function onKeyboardInputMuteChanged() {
      root.showHardwareFeedback("Microphone", Audio.State.inputMuted ? 0 : 1);
    }
  }
  function showHardwareFeedback(kind, value) {
    if (NiriMsg.focusedOutputName !== ""
        && Displays.sidebarFor(NiriMsg.focusedOutputName) !== root.screen.name) return;
    root.kind = kind;
    root.value = value;
    root.showing = true;
    dismissTimer.restart();
  }
  Process {
    command: ["python3", Quickshell.shellDir + "/settings/appearance/control.py", "watch-keyboard-backlight"]
    running: true
    stdout: SplitParser {
      onRead: data => root.showHardwareFeedback("Keyboard backlight", Number(data))
    }
  }
  Timer { id: dismissTimer; interval: 1200; onTriggered: root.showing = false }

  component Indicator: Item {
    id: card
    required property real value
    width: Theme.sidebarCardExpandedWidth
    height: 36
    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.label

    Row {
      visible: root.kind !== "Keyboard backlight"
      anchors.centerIn: parent
      spacing: 9
      Image {
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        source: root.kind === "Microphone"
            ? Quickshell.iconPath(Audio.State.inputMuted
                ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic")
            : root.kind === "Keyboard backlight" ? Quickshell.iconPath("keyboard-brightness-symbolic")
            : "assets/brightness.svg"
        sourceSize: Qt.size(32, 32)
        layer.enabled: root.kind !== "Brightness"
        layer.effect: MultiEffect {
          brightness: 1
          colorization: 1
          colorizationColor: Theme.colors.text
        }
      }
      Row {
        visible: root.kind === "Brightness"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Repeater {
          model: 10
          Rectangle {
            required property int index
            width: 6
            height: 6
            radius: 3
            color: index < Math.round(Theme.clamp01(card.value) * 10) ? Theme.colors.text
                : Theme.colors.feedbackDotOff
          }
        }
      }
      Text {
        visible: root.kind === "Microphone"
        anchors.verticalCenter: parent.verticalCenter
        text: root.kind === "Microphone" ? (Audio.State.inputMuted ? "Muted" : "Unmuted")
            : Math.round(root.value * 100) + "%"
        color: Theme.colors.text
        font.family: Theme.fontFamily
        font.pixelSize: 12
      }
    }
    Slider {
      x: 25
      width: parent.width - 25
      height: parent.height
      leftPadding: 13
      rightPadding: 13
      visible: root.kind === "Keyboard backlight"
      externalValue: card.value
      trackColor: Theme.colors.sidebarSliderTrack
      interactive: false
      hoverEnabled: false
    }
    Image {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.kind === "Keyboard backlight"
      width: 16
      height: 16
      source: Quickshell.iconPath("keyboard-brightness-symbolic")
      sourceSize: Qt.size(32, 32)
      layer.enabled: true
      layer.effect: MultiEffect {
        brightness: 1
        colorization: 1
        colorizationColor: Theme.colors.text
      }
    }
  }

  Indicator {
    anchors.fill: parent
    value: root.value
  }

  LazyLoader {
    id: feedback
    active: root.showing && root.collapsed
    PanelWindow {
      screen: root.screen
      color: "transparent"
      BackgroundEffect.blurRegion: Theme.translucent ? popupCard.blurRegion : null
      implicitWidth: Theme.sidebarCardExpandedWidth + (root.collapsed ? 134 : 0)
      implicitHeight: root.collapsed ? 67 + 36 + 40 : 36
      anchors { left: true; bottom: true }
      margins.left: root.collapsed ? Math.round((screen.width + Theme.sidebarOuterMargin
          + Theme.sidebarCardCollapsedWidth - implicitWidth) / 2) : Theme.sidebarOuterMargin
      margins.bottom: root.collapsed ? 0 : Math.round(root.expandedBottomMargin)
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "pond-brightness"
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      mask: Region {}

      Shadow {
        visible: root.collapsed
        anchors.fill: popupCard
        cornerRadius: PanelStyle.radius
        shadows: PanelStyle.controlShadows
      }
      Card {
        id: popupCard
        x: 67
        y: 67
        width: Theme.sidebarCardExpandedWidth
        height: 36
        radius: PanelStyle.radius
        classicColor: PanelStyle.surface
      }
      Indicator {
        id: indicator
        x: popupCard.x + 12
        y: popupCard.y + 2
        width: popupCard.width - 24
        height: 32
        value: root.value
      }
    }
  }
}
