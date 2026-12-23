pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import "." as Apps
import ".." as Shell

// Pinned apps, then the other apps open on the desktop shown, in the middle of
// the sidebar. A dot marks the apps open on this desktop, and clicking one goes
// to its window here or opens it here. One row on the top and bottom edges; a
// grid, or one column when collapsed, on the sides.
Shell.Card {
  id: root
  property bool horizontal: false
  property real collapseProgress: 0
  property real maximumLength: 10000
  property bool pickerOpen: false
  // The output this sidebar is on. It also stands in for outputs without one.
  property string outputName: ""
  signal pickerRequested
  // mode: "switch" to an open window if there is one, open a "new" one, or one "below".
  signal launchRequested(var entry, string mode)
  readonly property bool hovered: cardHovered
  property bool pressed: false
  readonly property bool compact: horizontal || collapseProgress >= 0.56
  readonly property string shownOutput:
      Shell.Displays.sidebarFor(Shell.NiriMsg.focusedOutputName) === outputName
          ? Shell.NiriMsg.focusedOutputName : outputName
  readonly property var workspace: Shell.NiriMsg.workspaces
      .find(w => w.output === shownOutput && w.isActive) ?? null
  // App key -> its windows on the desktop shown.
  readonly property var windowsHere: {
    const byApp = {};
    if (workspace === null) return byApp;
    for (const w of Shell.NiriMsg.workspaceWindows(workspace.id)) {
      const key = Shell.NiriMsg.windowApp(w.appId).key;
      (byApp[key] = byApp[key] || []).push(w);
    }
    return byApp;
  }
  readonly property var items: {
    const items = Apps.State.pinned.map(entry => ({
      key: entry.id, entry: entry, name: entry.name, iconSource: Apps.State.iconSource(entry)
    }));
    if (workspace === null) return items;
    for (const w of Shell.NiriMsg.workspaceWindows(workspace.id)) {
      const app = Shell.NiriMsg.windowApp(w.appId);
      if (!items.some(item => item.key === app.key)) items.push(app);
    }
    return items;
  }
  readonly property bool empty: items.length === 0
  readonly property int count: Math.max(1, items.length)
  function activate(item, mode) {
    if (mode === "switch" && Shell.NiriMsg.cycleWindows(windowsHere[item.key] || [])) return;
    if (item.entry) launchRequested(item.entry, mode === "switch" ? "new" : mode);
  }
  readonly property int buttonSize: compact ? 32 : Shell.Theme.workspaceControlSize
  readonly property int columns: horizontal ? count : compact ? 1 : Shell.Theme.workspaceGridColumns
  readonly property real naturalLength: (horizontal ? grid.width : grid.height) + 16
  width: horizontal ? Math.max(48, Math.min(maximumLength, naturalLength))
      : Shell.Theme.lerp(Shell.Theme.sidebarCardExpandedWidth, Shell.Theme.sidebarCardCollapsedWidth,
          Shell.Theme.collapseWidth(collapseProgress))
  height: horizontal ? Shell.Placement.barHeight : Math.max(48, Math.min(maximumLength, naturalLength))
  onXChanged: blurRegion.changed()
  onYChanged: blurRegion.changed()

  Flickable {
    id: view
    x: root.horizontal ? 8 : 0
    y: root.horizontal ? 0 : 8
    width: parent.width - 2 * x
    height: parent.height - 2 * y
    contentWidth: root.horizontal ? grid.width : width
    contentHeight: root.horizontal ? height : grid.height
    interactive: contentWidth > width || contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    WheelHandler {
      enabled: view.interactive
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: event => {
        const delta = event.angleDelta.y || event.angleDelta.x;
        if (root.horizontal)
          view.contentX = Math.max(0, Math.min(view.contentWidth - view.width, view.contentX - delta));
        else
          view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, view.contentY - delta));
      }
    }
    Grid {
      id: grid
      x: root.horizontal ? 0 : Math.round((view.width - width) / 2)
      y: root.horizontal ? Math.round((view.height - height) / 2) : 0
      columns: root.columns
      spacing: 8
      Repeater {
        model: ScriptModel { values: root.items; objectProp: "key" }
        delegate: AppButton {
          id: app
          required property var modelData
          readonly property bool openHere: (root.windowsHere[modelData.key] || []).length > 0
          name: (openHere ? "Switch to " : "Open ") + modelData.name
          onActivated: mode => root.activate(app.modelData, mode)
          IconImage {
            anchors.centerIn: parent
            width: root.compact ? 22 : 26; height: width
            source: app.modelData.iconSource
            asynchronous: true
            smooth: true
          }
          Apps.RunningDot {
            running: app.openHere
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -1 }
          }
        }
      }
      AppButton {
        visible: root.empty
        name: "Pin apps"
        selected: root.pickerOpen
        onActivated: root.pickerRequested()
        Image {
          anchors.centerIn: parent
          width: 16; height: 16; sourceSize: Qt.size(32, 32)
          source: "../assets/navigation/plus.svg"
          opacity: parent.hovered || parent.selected ? 1 : 0.6
        }
      }
    }
  }

  // Right-click anywhere on the pill opens the list, to pin more or unpin.
  TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: root.pickerRequested()
  }

  component AppButton: Rectangle {
    id: button
    property string name
    property bool selected: false
    readonly property bool hovered: pointer.containsMouse
    signal activated(string mode)
    width: root.buttonSize; height: root.buttonSize
    radius: width / 2
    color: hovered || selected ? Shell.Theme.workspaceControlHover : Qt.alpha(Shell.Theme.workspaceControlHover, 0)
    scale: pointer.pressed ? 0.88 : 1
    Behavior on color { ColorAnimation { duration: Shell.Theme.sidebarHoverDuration; easing.type: Easing.OutCubic } }
    Behavior on scale { Shell.HoverAnimation {} }
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: activated("switch")
    MouseArea {
      id: pointer
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton
      onPressedChanged: root.pressed = pressed
      cursorShape: Qt.PointingHandCursor
      onClicked: mouse => button.activated(
          mouse.modifiers & Qt.ShiftModifier ? "below" : mouse.button === Qt.MiddleButton ? "new" : "switch")
    }
  }
}
