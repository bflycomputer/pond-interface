pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import "." as Desktop
import ".." as Shell
import "../apps" as Apps

// Apps in a grid, one per desktop cell. Scrolls when there are more than fit.
Item {
  id: root
  required property var widget
  readonly property var apps: widget.apps
      .map(id => Apps.State.available.find(entry => entry.id === id)).filter(Boolean)
  function pick() { if (widget.id) Desktop.State.pickingId = widget.id; }

  TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: root.pick()
  }

  GridView {
    id: grid
    anchors.fill: parent
    cellWidth: Math.floor(width / root.widget.cols)
    cellHeight: Math.floor(height / root.widget.rows)
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    clip: true
    model: root.apps
    Shell.ScrollWheel { view: grid }
    delegate: Item {
      id: app
      required property var modelData
      width: grid.cellWidth; height: grid.cellHeight
      Accessible.role: Accessible.Button
      Accessible.name: "Open " + modelData.name
      Accessible.onPressAction: Shell.NiriMsg.openApp(modelData)
      Rectangle {
        anchors { fill: parent; margins: 4 }
        radius: 12
        color: pointer.containsMouse ? Shell.Theme.workspaceControlHover
            : Qt.alpha(Shell.Theme.workspaceControlHover, 0)
        scale: pointer.pressed ? 0.94 : 1
        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on scale { Shell.HoverAnimation {} }
        Column {
          anchors.centerIn: parent
          width: parent.width - 8
          spacing: 6
          IconImage {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 44; height: 44
            source: Apps.State.iconSource(app.modelData)
            asynchronous: true
          }
          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: app.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight
            color: Shell.Theme.sidebarForeground
            font.family: Shell.Theme.fontFamily; font.pixelSize: 12
          }
        }
        Apps.RunningDot {
          entry: app.modelData
          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
        }
      }
      MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.MiddleButton) app.modelData.execute();
          else Shell.NiriMsg.openApp(app.modelData);
        }
      }
    }
  }

  Rectangle {
    anchors.centerIn: parent
    visible: root.apps.length === 0
    width: 44; height: 44; radius: 22
    color: add.containsMouse ? Shell.Theme.workspaceControlHover : "transparent"
    border.width: add.containsMouse ? 0 : 1
    border.color: Shell.Theme.workspaceIconOutline
    Accessible.role: Accessible.Button
    Accessible.name: "Choose apps"
    Accessible.onPressAction: root.pick()
    Image {
      anchors.centerIn: parent
      width: 16; height: 16; sourceSize: Qt.size(32, 32)
      source: "../assets/navigation/plus.svg"
    }
    MouseArea {
      id: add
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.pick()
    }
  }
}
