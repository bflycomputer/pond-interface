pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "." as Apps
import ".." as Shell
import "../settings/system" as System

// Searchable app list for pinning and unpinning, opened from the pinned pill.
PanelWindow {
  id: root
  required property var bar

  screen: bar.screen
  visible: bar.popup === "apps"
  color: "transparent"
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? cardBlur : null
  Region { id: cardBlur; item: card; radius: card.radius }
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-settings-apps-" + (screen ? screen.name : "unknown")
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  mask: Region {
    intersection: Intersection.Subtract
    regions: [root.bar.screenMask]
  }

  onVisibleChanged: {
    if (!visible) return;
    search.input.clear();
    list.positionViewAtBeginning();
    search.input.forceActiveFocus();
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onClicked: root.bar.popup = ""
  }

  Shell.Shadow {
    anchors.fill: card
    cornerRadius: card.radius
    shadows: Shell.PanelStyle.frontShadows
  }

  Rectangle {
    id: card
    x: root.bar.popupX(width, root.bar.pinnedCenterX)
    y: root.bar.popupY(height, root.bar.pinnedCenterY)
    width: Shell.PanelStyle.width
    height: Math.min(460, root.height - 90)
    radius: Shell.PanelStyle.radius
    color: Shell.PanelStyle.panelGradient ? "transparent" : Shell.PanelStyle.panelSurface
    onXChanged: cardBlur.changed()
    onYChanged: cardBlur.changed()
    Keys.onEscapePressed: root.bar.popup = ""
    Shell.GradientFill { fill: Shell.PanelStyle.panelGradient }
    Shell.PanelBorder { radius: card.radius }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    System.Search {
      id: search
      x: 8; y: 8; width: parent.width - 16; height: 44
      placeholder: "Pin an app"
      onAccepted: if (input.text.trim() && list.count) Apps.State.toggle(list.model[0].id)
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
        readonly property bool chosen: Apps.State.isPinned(modelData.id)
        width: list.width; height: 44; radius: 12
        color: hover.hovered || (search.input.text.trim() && index === 0)
            ? Shell.PanelStyle.rowHover : "transparent"
        Accessible.role: Accessible.CheckBox
        Accessible.name: modelData.name
        Accessible.checked: chosen
        Accessible.onPressAction: Apps.State.toggle(modelData.id)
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
        TapHandler { onTapped: Apps.State.toggle(row.modelData.id) }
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
}
