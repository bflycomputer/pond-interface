import QtQuick
import QtQuick.Effects
import "." as Updates
import ".." as Shell
import "../settings" as Settings

Rectangle {
  id: root
  readonly property string status: Updates.State.status
  readonly property bool actionable: status !== "updating"
  readonly property bool restartHovered: status === "restart" && pointer.containsMouse
  readonly property bool whatsNewShown: status === "available" && Updates.State.major
      && (hoverArea.hovered || activeFocus || whatsNew.activeFocus)
  readonly property color accent: status === "complete" ? "#cef058" : "#cba6f7"
  readonly property color foreground: restartHovered ? "#3f1d68" : accent

  function openWhatsNew() {
    Settings.State.close();
    Qt.openUrlExternally("https://butterfly.so/pond/updates");
  }

  function activate() {
    if (status === "available") Updates.State.start();
    else if (status === "complete") Updates.State.status = "";
    else if (status === "restart") Settings.State.requestSessionAction("reboot");
  }

  implicitWidth: content.width + 24
  implicitHeight: 40
  radius: 8
  color: restartHovered ? accent
      : Qt.alpha(accent, status === "available" && pointer.containsMouse ? 0.2 : 0.1)
  activeFocusOnTab: actionable
  Accessible.role: actionable ? Accessible.Button : Accessible.StaticText
  Accessible.name: label.text
  Accessible.onPressAction: activate()
  Keys.onReturnPressed: activate()
  Keys.onSpacePressed: activate()

  Row {
    id: content
    anchors.centerIn: parent
    spacing: 6

    Image {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.status === "complete"
      source: Qt.resolvedUrl("../assets/updates/complete.svg")
    }
    Image {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.status === "restart"
      source: Qt.resolvedUrl("../assets/updates/restart.svg")
      layer.enabled: true
      layer.effect: MultiEffect { colorization: 1; colorizationColor: root.foreground }
    }
    Updates.Indicator {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.status === "updating"
    }
    Text {
      id: label
      anchors.verticalCenter: parent.verticalCenter
      text: ({
        available: "Update available", updating: "Updating",
        complete: "Update complete", restart: "Restart recommended"
      })[root.status] ?? ""
      color: root.foreground
      font.family: Shell.Theme.fontFamily
      font.pixelSize: 13
      font.weight: Font.Medium
    }
    Image {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.status === "available"
      source: Qt.resolvedUrl("../assets/updates/available.svg")
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.baseline: parent.top
    anchors.baselineOffset: -14
    visible: root.restartHovered
    text: "Click to restart"
    color: "#cba6f7"
    font.family: Shell.Theme.fontFamily
    font.pixelSize: 13
    font.weight: Font.Medium
  }

  Item {
    // Includes the 4px gap between the buttons, so What's new? doesn't vanish as the pointer crosses it.
    anchors.bottom: parent.bottom
    width: parent.width
    height: root.whatsNewShown ? 84 : parent.height
    HoverHandler { id: hoverArea }

    MouseArea {
      id: pointer
      anchors.bottom: parent.bottom
      width: parent.width
      height: root.height
      hoverEnabled: true
      cursorShape: root.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.activate()
    }

    Rectangle {
      id: whatsNew
      visible: root.whatsNewShown
      width: parent.width
      height: 40
      radius: 8
      color: whatsNewPointer.containsMouse || activeFocus ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
      activeFocusOnTab: true
      Accessible.role: Accessible.Link
      Accessible.name: whatsNewLabel.text
      Accessible.onPressAction: root.openWhatsNew()
      Keys.onReturnPressed: root.openWhatsNew()
      Keys.onSpacePressed: root.openWhatsNew()

      Text {
        id: whatsNewLabel
        anchors.centerIn: parent
        text: "What’s new?"
        color: "white"
        font.family: Shell.Theme.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
      }

      MouseArea {
        id: whatsNewPointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openWhatsNew()
      }
    }
  }
}
