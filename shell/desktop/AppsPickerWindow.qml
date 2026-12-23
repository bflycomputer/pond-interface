import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Desktop
import ".." as Shell
import "../apps" as Apps

// Chooses the apps of one desktop widget, next to that widget.
PanelWindow {
  id: root
  readonly property rect place: metrics.frame(Desktop.State.picking ?? { col: 0, row: 0, cols: 1, rows: 1 })
  color: "transparent"
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-settings-widget-apps"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? picker.blurRegion : null
  Desktop.Metrics { id: metrics; width: root.width; height: root.height }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onClicked: Desktop.State.pickingId = ""
  }
  Shell.Shadow {
    anchors.fill: picker
    cornerRadius: picker.radius
    shadows: Shell.PanelStyle.frontShadows
  }
  Apps.AppPicker {
    id: picker
    readonly property real beside: root.place.x + root.place.width + 10
    x: Math.round(beside + width + 10 <= root.width ? beside : Math.max(10, root.place.x - 10 - width))
    y: Math.round(Math.max(10, Math.min(root.place.y, root.height - height - 10)))
    height: Math.min(460, root.height - 20)
    placeholder: "Add an app"
    chosenIds: Desktop.State.picking?.apps ?? []
    onToggled: id => Desktop.State.toggleApp(Desktop.State.pickingId, id)
    onClosed: Desktop.State.pickingId = ""
    Component.onCompleted: reset()
  }
}
