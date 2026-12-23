pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import "." as Apps
import ".." as Shell
import "../settings/system" as System

// Searchable app list with a check beside every chosen app.
Shell.PanelBackground {
  id: root
  property string placeholder
  property var chosenIds: []
  signal toggled(string id)
  signal closed
  width: Shell.PanelStyle.width
  height: 460
  onXChanged: blurRegion.changed()
  onYChanged: blurRegion.changed()
  Keys.onEscapePressed: closed()

  function reset() {
    search.input.clear();
    list.positionViewAtBeginning();
    search.input.forceActiveFocus();
  }

  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

  System.Search {
    id: search
    x: 8; y: 8; width: parent.width - 16; height: 44
    placeholder: root.placeholder
    onAccepted: if (input.text.trim() && list.count) root.toggled(list.model[0].id)
  }

  ListView {
    id: list
    x: 8; y: 60
    width: parent.width - 16
    height: parent.height - y - 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: Apps.State.search(search.input.text)
    Shell.ScrollWheel { view: list }
    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index
      readonly property bool chosen: root.chosenIds.includes(modelData.id)
      width: list.width; height: 44; radius: 12
      color: hover.hovered || (search.input.text.trim() && index === 0)
          ? Shell.PanelStyle.rowHover : "transparent"
      Accessible.role: Accessible.CheckBox
      Accessible.name: modelData.name
      Accessible.checked: chosen
      Accessible.onPressAction: root.toggled(modelData.id)
      IconImage {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 24
        source: Apps.State.iconSource(row.modelData)
        asynchronous: true
      }
      Text {
        x: 48; width: parent.width - x - 44
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight
        color: Shell.Theme.colors.text; opacity: row.chosen ? 1 : 0.7
        font.family: Shell.Theme.fontFamily; font.pixelSize: 14
      }
      Image {
        visible: row.chosen
        x: parent.width - 32; anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20; sourceSize: Qt.size(40, 40)
        source: "../assets/installs/check.svg"
      }
      HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: root.toggled(row.modelData.id) }
    }
  }
  Text {
    anchors.centerIn: list
    visible: list.count === 0
    text: "No apps found"
    color: Shell.Theme.colors.text; opacity: 0.5
    font.family: Shell.Theme.fontFamily; font.pixelSize: 14
  }
}
