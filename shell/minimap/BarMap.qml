pragma ComponentBehavior: Bound
import QtQuick
import "." as Minimap
import ".." as Shell

// One-line workspace switcher for the top and bottom sidebar. Collapsed, only
// the active workspace lists its windows.
Shell.Card {
  id: root
  property var screen: null
  property bool compact: false
  property real maximumWidth: 10000
  readonly property string outputName: screen?.name ?? ""
  readonly property var displayNames: [outputName].concat(
      !compact && Shell.Displays.sidebars[0] === outputName
      ? Shell.Displays.order.filter(name => !Shell.Displays.hasSidebar(name)) : [])
  signal focusRequested(var workspaceId)
  signal windowRequested(var windowId)
  signal addRequested(var workspaceId)
  width: Math.max(48, Math.min(maximumWidth, displays.width + 8))
  height: Shell.Placement.barHeight

  Flickable {
    id: view
    x: 4
    width: parent.width - 8
    height: parent.height
    contentWidth: displays.width
    interactive: contentWidth > width
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    WheelHandler {
      enabled: view.interactive
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: event => view.contentX = Math.max(0, Math.min(view.contentWidth - view.width,
          view.contentX - (event.angleDelta.y || event.angleDelta.x)))
    }

    Row {
      id: displays
      height: parent.height
      Repeater {
        model: root.displayNames
        delegate: Row {
          id: display
          required property int index
          required property string modelData
          height: displays.height
          spacing: 4

          Text {
            visible: root.displayNames.length > 1
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 8; rightPadding: 4
            text: "Display " + Shell.Displays.number(display.modelData)
            color: Shell.Theme.sidebarForeground
            opacity: 0.5
            font { family: Shell.Theme.fontFamily; pixelSize: 11; weight: Font.Medium }
          }
          Repeater {
            model: Shell.NiriMsg.workspaceRows
            delegate: Rectangle {
              id: workspace
              required property var model
              readonly property bool active: !!model.isActive
              readonly property bool adds: !!model.isCreationRow && !active
              readonly property var windowItems: {
                try { return JSON.parse(model.windowsJson || "[]"); }
                catch (e) { return []; }
              }
              readonly property bool listed: !root.compact || active
              visible: model.outputName === display.modelData
                  || (display.index === 0 && model.outputName === "")
              anchors.verticalCenter: parent?.verticalCenter
              width: adds ? 40 : content.width + 8
              height: 40
              radius: 12
              color: active || pointer.containsMouse ? Shell.Theme.colors.workspaceCollapsedActive : "transparent"
              Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

              MouseArea {
                id: pointer
                anchors.fill: parent
                enabled: !workspace.adds
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.focusRequested(Number(workspace.model.workspaceId))
              }
              Row {
                id: content
                x: 4
                visible: !workspace.adds
                height: parent.height
                spacing: 4
                Text {
                  width: 28
                  anchors.verticalCenter: parent.verticalCenter
                  horizontalAlignment: Text.AlignHCenter
                  text: String(Number(workspace.model.sidebarWorkspaceNumber)
                      || Number(workspace.model.sidebarRowOrdinal) + 1).padStart(2, "0")
                  color: Shell.Theme.sidebarForeground
                  opacity: workspace.active ? 1 : 0.5
                  font { family: Shell.Theme.plexFontFamily; pixelSize: 13 }
                }
                Repeater {
                  model: workspace.listed ? workspace.windowItems.length : 0
                  delegate: Minimap.WindowIcon {
                    required property int index
                    anchors.verticalCenter: parent?.verticalCenter
                    controlSize: Shell.Theme.workspaceCollapsedControlSize
                    windowData: workspace.windowItems[index] || ({})
                    onActivated: windowId => root.windowRequested(windowId)
                  }
                }
              }
              Minimap.PlusButton {
                anchors.centerIn: parent
                width: 32; height: 32
                revealed: workspace.adds
                onActivated: root.addRequested(Number(workspace.model.workspaceId))
              }
            }
          }
        }
      }
    }
  }
}
