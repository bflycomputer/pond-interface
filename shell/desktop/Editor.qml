pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Desktop
import ".." as Shell

// Arrange mode: a floating gallery to drag widgets from, and the widgets already
// on this desktop to move, resize or remove. The grid shows while one is dragged.
PanelWindow {
  id: root
  readonly property var placed: Desktop.State.on(screen.name)
  // What is being dragged: { mode: "move" | "resize", type, id, cols, rows, col, row }.
  property var drag: null
  property point pointer
  property point grab
  readonly property point corner: Qt.point(pointer.x - grab.x, pointer.y - grab.y)
  readonly property bool overGallery: gallery.contains(gallery.mapFromItem(null, pointer.x, pointer.y))
  readonly property var target: {
    if (!drag) return null;
    let place;
    if (drag.mode === "resize") {
      place = { col: drag.col, row: drag.row,
        cols: Math.max(1, Math.min(metrics.columns - drag.col,
            Math.round((corner.x - metrics.left) / metrics.cell) - drag.col)),
        rows: Math.max(1, Math.min(metrics.rows - drag.row,
            Math.round((corner.y - metrics.top) / metrics.cell) - drag.row)) };
    } else {
      if (overGallery) return null;
      place = metrics.clamp({ cols: drag.cols, rows: drag.rows,
        col: Math.round((corner.x - metrics.left) / metrics.cell),
        row: Math.round((corner.y - metrics.top) / metrics.cell) });
    }
    place.free = metrics.free(place, placed, drag.id);
    return place;
  }

  color: "transparent"
  anchors { left: true; right: true; top: true; bottom: true }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pond-settings-widgets"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  BackgroundEffect.blurRegion: Shell.Theme.translucent ? blur : null
  Region {
    id: blur
    regions: Array.from(layer.children).concat(gallery).map(item => item.blurRegion).filter(Boolean)
  }
  Desktop.Metrics { id: metrics; width: root.width; height: root.height }

  function begin(what, grabPoint, point) {
    grab = grabPoint;
    pointer = point;
    drag = what;
  }
  function drop() {
    const what = drag, place = target;
    drag = null;
    if (!what || !place || !place.free) return;
    if (what.mode === "resize") Desktop.State.change(what.id, { col: place.col, row: place.row, cols: place.cols, rows: place.rows });
    else if (what.id) Desktop.State.change(what.id, { col: place.col, row: place.row });
    else Desktop.State.add(what.type, screen.name, place.col, place.row);
  }

  Item {
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: Desktop.State.stopEditing()
  }
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onClicked: Desktop.State.stopEditing()
  }

  Item {
    id: gridLines
    anchors.fill: parent
    opacity: root.target ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { Shell.HoverAnimation {} }
    Repeater {
      model: metrics.columns * metrics.rows
      delegate: Rectangle {
        required property int index
        x: metrics.left + index % metrics.columns * metrics.cell + 3
        y: metrics.top + Math.floor(index / metrics.columns) * metrics.cell + 3
        width: metrics.cell - 6; height: metrics.cell - 6
        radius: 12
        color: Qt.alpha(Shell.Theme.colors.text, 0.04)
        border.color: Qt.alpha(Shell.Theme.colors.text, 0.16)
      }
    }
    Rectangle {
      readonly property rect place: root.target ? metrics.frame(root.target) : Qt.rect(0, 0, 0, 0)
      readonly property color tone: root.target?.free ? Shell.Theme.colors.accent : "#FB9B89"
      visible: !!root.target
      x: place.x; y: place.y; width: place.width; height: place.height
      radius: Shell.Theme.sidebarCardRadius
      color: Qt.alpha(tone, 0.22)
      border { width: 2; color: tone }
    }
  }

  Item {
    id: layer
    anchors.fill: parent
    Repeater {
      model: root.placed
      delegate: Desktop.WidgetFrame {
        id: frame
        required property var modelData
        readonly property rect place: metrics.frame(modelData)
        widget: modelData
        interactive: false
        contentClipped: false
        x: place.x; y: place.y; width: place.width; height: place.height
        opacity: root.drag?.id === modelData.id ? 0.35 : 1

        HoverHandler { cursorShape: move.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        DragHandler {
          id: move
          target: null
          dragThreshold: 4
          onActiveChanged: {
            if (active) {
              const press = centroid.scenePressPosition;
              root.begin(Object.assign({ mode: "move", id: frame.modelData.id, type: frame.modelData.type },
                  metrics.clamp(frame.modelData)), Qt.point(press.x - frame.x, press.y - frame.y), centroid.scenePosition);
            } else root.drop();
          }
          onCentroidChanged: if (active) root.pointer = centroid.scenePosition
        }
        // Resize from the bottom right corner.
        Item {
          x: parent.width - width; y: parent.height - height
          width: 28; height: 28
          Rectangle {
            x: 10; y: 10; width: 10; height: 10; radius: 5
            color: Shell.Theme.colors.accent
            scale: resizeHover.hovered || resize.active ? 1.3 : 1
            Behavior on scale { Shell.HoverAnimation {} }
          }
          HoverHandler { id: resizeHover; cursorShape: Qt.SizeFDiagCursor }
          DragHandler {
            id: resize
            target: null
            dragThreshold: 2
            onActiveChanged: {
              if (active) {
                const press = centroid.scenePressPosition;
                root.begin(Object.assign({ mode: "resize", id: frame.modelData.id, type: frame.modelData.type },
                    metrics.clamp(frame.modelData)), Qt.point(press.x - frame.x - frame.width, press.y - frame.y - frame.height),
                    centroid.scenePosition);
              } else root.drop();
            }
            onCentroidChanged: if (active) root.pointer = centroid.scenePosition
          }
        }
        Rectangle {
          x: parent.width - 22; y: -8
          width: 30; height: 30; radius: 15
          color: removeHover.hovered ? Shell.PanelStyle.closeHover : Shell.Theme.colors.menuSurface
          border.color: Shell.PanelStyle.border
          Accessible.role: Accessible.Button
          Accessible.name: "Remove widget"
          Accessible.onPressAction: Desktop.State.remove(frame.modelData.id)
          Image {
            anchors.centerIn: parent
            width: 16; height: 16; sourceSize: Qt.size(32, 32)
            source: "../assets/wifi/close.svg"
          }
          HoverHandler { id: removeHover; cursorShape: Qt.PointingHandCursor }
          TapHandler {
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: Desktop.State.remove(frame.modelData.id)
          }
        }
      }
    }
  }

  // Floating gallery. Drag its header to move it out of the way.
  Shell.Shadow {
    anchors.fill: gallery
    cornerRadius: gallery.radius
    shadows: Shell.PanelStyle.frontShadows
  }
  Shell.PanelBackground {
    id: gallery
    width: Shell.PanelStyle.width
    height: list.y + list.height + 16
    x: Math.round((root.width - width) / 2)
    y: Math.round((root.height - height) / 2)
    opacity: root.drag && !root.overGallery ? 0.5 : 1
    Behavior on opacity { Shell.HoverAnimation {} }
    onXChanged: blurRegion.changed()
    onYChanged: blurRegion.changed()
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Item {
      width: parent.width; height: 60
      Text {
        x: 20; anchors.verticalCenter: parent.verticalCenter
        text: "Widgets"
        color: Shell.Theme.colors.text
        font.family: Shell.Theme.titleFontFamily; font.pixelSize: 22
      }
      HoverHandler { cursorShape: Qt.SizeAllCursor }
      DragHandler {
        target: gallery
        xAxis { minimum: 0; maximum: root.width - gallery.width }
        yAxis { minimum: 0; maximum: root.height - gallery.height }
      }
      Shell.PanelCloseButton {
        x: parent.width - width - 10; anchors.verticalCenter: parent.verticalCenter
        Accessible.role: Accessible.Button
        Accessible.name: "Done"
        onClicked: Desktop.State.stopEditing()
      }
    }
    Column {
      id: list
      x: 16; y: 60
      width: parent.width - 32
      spacing: 8
      Repeater {
        model: Desktop.State.types
        delegate: Rectangle {
          id: item
          required property var modelData
          width: list.width; height: 76; radius: 12
          color: itemHover.hovered ? Shell.PanelStyle.controlHover : Shell.PanelStyle.controlFill
          Accessible.role: Accessible.Button
          Accessible.name: "Add " + modelData.name + " widget"
          Accessible.onPressAction: place()
          function place() {
            const spot = metrics.firstFree(modelData.cols, modelData.rows, root.placed);
            if (spot) Desktop.State.add(modelData.type, root.screen.name, spot.col, spot.row);
          }
          Grid {
            x: 14; anchors.verticalCenter: parent.verticalCenter
            columns: item.modelData.cols; spacing: 4
            Repeater {
              model: item.modelData.cols * item.modelData.rows
              Rectangle { width: 12; height: 12; radius: 4; color: Shell.Theme.colors.accent; opacity: 0.8 }
            }
          }
          Text {
            x: 92; y: 18
            text: item.modelData.name; color: Shell.Theme.colors.text
            font.family: Shell.Theme.fontFamily; font.pixelSize: 15; font.weight: Font.Medium
          }
          Text {
            x: 92; y: 40; width: parent.width - x - 8
            text: item.modelData.hint; color: Shell.Theme.colors.text; opacity: 0.6
            elide: Text.ElideRight
            font.family: Shell.Theme.fontFamily; font.pixelSize: 12
          }
          HoverHandler { id: itemHover; cursorShape: pull.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
          TapHandler { onTapped: item.place() }
          DragHandler {
            id: pull
            target: null
            dragThreshold: 4
            onActiveChanged: {
              if (active) root.begin({ mode: "move", type: item.modelData.type, id: "",
                  cols: item.modelData.cols, rows: item.modelData.rows },
                  Qt.point(60, 40), centroid.scenePosition);
              else root.drop();
            }
            onCentroidChanged: if (active) root.pointer = centroid.scenePosition
          }
        }
      }
      Text {
        width: parent.width
        topPadding: 4
        text: "Drag a widget onto the desktop"
        color: Shell.Theme.colors.text; opacity: 0.5
        horizontalAlignment: Text.AlignHCenter
        font.family: Shell.Theme.fontFamily; font.pixelSize: 12
      }
    }
  }

  // The widget under the pointer while it is moved.
  Loader {
    active: root.drag?.mode === "move"
    x: root.corner.x; y: root.corner.y
    opacity: 0.85
    sourceComponent: Desktop.WidgetFrame {
      widget: Desktop.State.find(root.drag.id)
          ?? ({ id: "", type: root.drag.type, cols: root.drag.cols, rows: root.drag.rows, apps: [] })
      interactive: false
      width: widget.cols * metrics.cell - metrics.gap
      height: widget.rows * metrics.cell - metrics.gap
      scale: 1.02
    }
  }
}
