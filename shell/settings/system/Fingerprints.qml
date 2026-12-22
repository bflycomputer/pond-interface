pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "." as System
import ".." as Settings
import "../.." as Shell

Settings.Modal {
  id: root
  objectName: "fingerprintsPanel"
  title: "Fingerprints"; closeLabel: "Back to Password & Fingerprints"; bodyTop: 92
  contentHeight: fields.height + 30
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: Settings.State.back()

  component Entry: Rectangle {
    id: entry
    property string text
    property real textX: 52
    readonly property bool highlighted: hover.hovered || activeFocus
    signal clicked
    width: fields.width; height: 51; radius: 12
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Text {
      x: entry.textX; anchors.verticalCenter: parent.verticalCenter
      text: entry.text; color: Shell.Theme.colors.text; opacity: 0.7
      font.family: Shell.Theme.fontFamily; font.pixelSize: 15
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: entry.clicked() }
  }

  Column {
    id: fields
    x: 30; width: root.width - 60; spacing: 8
    Repeater {
      model: System.Reader.fingers
      delegate: Entry {
        id: finger
        required property var modelData
        objectName: "fingerprint-" + modelData.id
        text: modelData.name
        color: highlighted ? Qt.alpha("#FA6D80", 0.12) : Shell.Theme.colors.settingsRow
        Accessible.name: "Remove " + text
        onClicked: System.Reader.remove(modelData.id)
        Image {
          x: 12; y: 10; width: 32; height: 32; sourceSize: Qt.size(64, 64)
          source: Qt.resolvedUrl("../../assets/settings/fingerprint.svg")
        }
        Image {
          x: 484; y: 15; width: 20; height: 20; sourceSize: Qt.size(40, 40)
          source: Qt.resolvedUrl("../../assets/settings/trash.svg")
          opacity: finger.highlighted ? 1 : 0.7
          layer.enabled: finger.highlighted
          layer.effect: MultiEffect { colorization: 1; colorizationColor: "#FA6D80" }
        }
      }
    }
    Entry {
      objectName: "fingerprintAdd"
      enabled: !System.Reader.full
      text: enabled ? "Add a fingerprint" : "Maximum fingerprints reached"
      textX: enabled ? 52 : 20
      color: highlighted ? Shell.PanelStyle.controlHover : "transparent"
      border.color: Shell.Theme.colors.settingsRow
      onClicked: System.Reader.enroll()
      Image {
        x: 16; y: 14; width: 24; height: 24; sourceSize: Qt.size(48, 48)
        visible: parent.enabled
        source: Qt.resolvedUrl("../../assets/navigation/plus.svg")
      }
    }
  }
}
