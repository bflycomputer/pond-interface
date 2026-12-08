pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import "." as Minimap
import ".." as Shell

Shell.Card {
  id: root

  property var screen: null
  property real collapseProgress: 0
  readonly property real widthProgress: Shell.Theme.collapseWidth(collapseProgress)
  readonly property real heightProgress: Shell.Theme.collapseHeight(collapseProgress)
  property real maximumHeight: 10000
  readonly property alias dragSession: dragSession
  signal focusRequested(var workspaceId)
  signal focusWindowRequested(var windowId)
  signal closeWindowRequested(var windowId)
  signal addRequested(var workspaceId)

  readonly property real expandedOpacity:
      collapseProgress < 0.56 ? 1 : 0
  readonly property real collapsedOpacity:
      collapseProgress >= 0.56 ? 1 : 0
  readonly property string outputName: screen?.name ?? ""
  readonly property var displayNames: [outputName].concat(
      Shell.Displays.order.filter(name => name !== outputName))
  readonly property var pinnedDisplays: Shell.Displays.sidebars[0] === outputName
      ? Shell.Displays.order.filter(name => !Shell.Displays.hasSidebar(name)) : []
  property var openDisplays: ({})
  property var dragOpenDisplays: ({})
  readonly property real expandedNaturalHeight: sections.height
  readonly property real collapsedNaturalHeight: collapsedColumn.children.reduce(
      (height, row) => height + (row.targetHeight ?? 0), 0)
  readonly property real naturalHeight: Shell.Theme.lerp(
      expandedNaturalHeight, collapsedNaturalHeight,
      Shell.Theme.collapseHeight(collapseProgress))
  readonly property bool workspaceNumbersRevealed: expandedLayer.enabled
      && (expandedComponentHover.hovered
          || (dragSession.active && (!dragSession.windowDrag || Shell.Theme.translucent)))

  focus: dragSession.active
  Keys.onEscapePressed: dragSession.cancel()
  onCollapseProgressChanged: if (collapseProgress >= 0.56) dragSession.cancel()

  Minimap.DragSession {
    id: dragSession
    parent: root.Window.window?.contentItem ?? root
    onActiveChanged: if (!active) root.dragOpenDisplays = ({})
  }

  property var iconColors: ({})
  property var iconColorQueue: []

  function requestIconColor(url) {
    if (!(url in iconColors) && !iconColorQueue.includes(url))
      iconColorQueue = iconColorQueue.concat(url);
  }

  function finishIconColor(color) {
    iconColorSource.busy = false;
    iconColorQuantizer.source = "";
    iconColors = Object.assign({}, iconColors, { [iconColorQueue[0]]: color });
    iconColorQueue = iconColorQueue.slice(1);
  }

  // ColorQuantizer needs a file; theme icons use an image-provider URL.
  Image {
    id: iconColorSource
    readonly property string imageFile: Quickshell.env("XDG_RUNTIME_DIR")
        + "/pond-icon-" + Quickshell.processId + "-" + Qt.md5(String(iconColorSource)) + ".png"
    readonly property bool ready: status === Image.Ready && Boolean(Window.window?.visible)
    property bool busy: false
    width: 32
    height: 32
    visible: false
    asynchronous: true
    source: root.iconColorQueue[0] ?? ""
    onReadyChanged: if (ready) Qt.callLater(capture)
    onSourceChanged: if (ready) Qt.callLater(capture)
    onStatusChanged: if (status === Image.Error) Qt.callLater(root.finishIconColor)
    function capture() {
      if (!ready || busy)
        return;
      busy = true;
      const started = grabToImage(result => {
        if (result.saveToFile(imageFile))
          iconColorQuantizer.source = "file://" + imageFile;
        else
          root.finishIconColor();
      });
      if (!started)
        root.finishIconColor();
    }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", imageFile])
  }

  ColorQuantizer {
    id: iconColorQuantizer
    depth: 0
    rescaleSize: 32
    onColorsChanged: if (source.toString()) root.finishIconColor(colors[0])
  }

  function windowIndex(workspaceId, items, index) {
    if (!dragSession.windowDrag || !dragSession.active)
      return index;
    const sourceIndex = items.findIndex(w => w.winId === dragSession.source.windowData.winId);
    const compact = index - (sourceIndex >= 0 && index > sourceIndex ? 1 : 0);
    return compact + (dragSession.destination?.workspaceId === workspaceId
        && compact >= dragSession.destination.slot ? 1 : 0);
  }

  function rowOffset(workspaceId, number, outputName) {
    if (!dragSession.active || dragSession.windowDrag || number < 1)
      return 0;
    const source = dragSession.source;
    if (source.workspaceId === workspaceId)
      return dragSession.rowOffset;
    if (source.outputName !== outputName)
      return 0;
    const target = dragSession.destination?.number ?? source.number;
    if (number > source.number && number <= target) return -Shell.Theme.workspaceRowPitch;
    if (number < source.number && number >= target) return Shell.Theme.workspaceRowPitch;
    return 0;
  }

  function setDisplayOpen(name, open) {
    openDisplays = Object.assign({}, openDisplays, {[name]: open});
  }
  width: Shell.Theme.lerp(Shell.Theme.sidebarCardExpandedWidth,
      Shell.Theme.sidebarCardCollapsedWidth, widthProgress)
  height: Math.min(maximumHeight, naturalHeight)
  radius: Shell.Theme.translucent
      ? Shell.Theme.lerp(12, Shell.Theme.sidebarCardRadius, widthProgress)
      : Shell.Theme.sidebarCardRadius
  color: Shell.Theme.translucent
      ? (cardHovered || (dragSession.active && dragSession.windowDrag)
          ? Shell.Theme.sidebarCardHoverFill : Shell.Theme.sidebarCardFill)
      : classicColor
  // The number hit target reaches ten pixels outside the expanded card. The
  // panel gutter contains it; clipping returns once the compact layer takes
  // over so its top and bottom rows retain the card radius.
  contentClipped: collapseProgress >= 0.56

  Item {
    id: expandedLayer
    x: -10
    width: root.width - x
    height: root.height
    clip: true
    opacity: root.expandedOpacity
    visible: opacity > 0.001
    enabled: root.collapseProgress < 0.56

    HoverHandler {
      id: expandedComponentHover
      enabled: expandedLayer.enabled
    }

    Column {
      id: sections
      width: expandedLayer.width

      Repeater {
        model: root.displayNames

        delegate: Item {
          id: section

          required property int index
          required property string modelData

          readonly property bool own: index === 0
          readonly property bool header: !own || root.pinnedDisplays.length > 0
          readonly property bool shown: own || root.pinnedDisplays.includes(modelData)
              || (dragSession.active && dragSession.windowDrag)
          readonly property bool open: !header || (root.openDisplays[modelData] ?? own)
              || !!root.dragOpenDisplays[modelData]
          property real shownProgress: shown ? 1 : 0
          property real openProgress: open ? 1 : 0
          readonly property int visibleRowCount: expandedColumn.height > 0
              ? Math.round((expandedColumn.height + Shell.Theme.workspaceRowGap)
                           / Shell.Theme.workspaceRowPitch)
              : 0
          readonly property int renderedRowCount: Math.max(
              Shell.Theme.workspaceGridMinimumRows, visibleRowCount)
          readonly property real gridHeight:
              visibleRowCount <= Shell.Theme.workspaceGridMinimumRows
              ? Shell.Theme.workspaceGridMinimumHeight
              : Shell.Theme.workspaceContentPadding * 2
                + visibleRowCount * Shell.Theme.workspaceControlSize
                + (visibleRowCount - 1) * Shell.Theme.workspaceRowGap

          function matches(outputName) {
            return outputName === modelData || (own && (outputName === "" || !root.screen));
          }

          function numberedWorkspaceCount() {
            let count = 0;
            for (let i = 0; i < Shell.NiriMsg.workspaceRows.count; i++) {
              const row = Shell.NiriMsg.workspaceRows.get(i);
              if (matches(row.outputName))
                count = Math.max(count, row.sidebarWorkspaceNumber);
            }
            return count;
          }

          onShownChanged: if (!shown) root.setDisplayOpen(modelData, false)

          visible: shownProgress > 0
          width: sections.width
          height: shownProgress * (header
              ? Shell.Theme.lerp(40, 28 + gridHeight, openProgress) : gridHeight)
          Behavior on shownProgress { Shell.Motion { duration: 220 } }
          Behavior on openProgress { Shell.Motion { duration: 220 } }

          Rectangle {
            visible: !section.own && root.collapseProgress === 0
            x: 12 - expandedLayer.x
            y: -1
            width: Shell.Theme.sidebarCardExpandedWidth - 24
            height: 1
            color: Shell.Theme.sidebarDivider
          }

          Item {
            id: displayHeader
            readonly property bool highlighted: displayHover.hovered || displayDrop.containsDrag
            visible: section.header && root.collapseProgress === 0
            x: -expandedLayer.x
            width: Shell.Theme.sidebarCardExpandedWidth
            height: section.open ? 28 : 40

            FontMetrics {
              id: displayMetrics
              font: displayName.font
            }

            Text {
              id: displayName
              x: 12
              y: 15 + displayMetrics.capitalHeight - baselineOffset
              text: "Display " + Shell.Displays.number(section.modelData)
              color: Shell.Theme.sidebarForeground
              opacity: displayHeader.highlighted ? 1 : 0.7
              font.family: Shell.Theme.fontFamily
              font.weight: Font.Medium
              font.pixelSize: 13
            }

            Image {
              x: 128
              y: 12
              width: 16
              height: 16
              source: "../assets/appearance/chevron.svg"
              rotation: section.open ? 180 : 0
            }

            HoverHandler { id: displayHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.setDisplayOpen(section.modelData, !section.open) }
            DropArea {
              id: displayDrop
              anchors.fill: parent
              keys: ["pond-window"]
              onEntered: root.dragOpenDisplays = Object.assign({}, root.dragOpenDisplays, {[section.modelData]: true})
            }
          }

          Item {
            id: sectionBody
            y: section.header ? 28 : 0
            width: parent.width
            height: section.shownProgress * section.openProgress * section.gridHeight
            clip: section.openProgress < 1 || section.shownProgress < 1
            enabled: section.open && section.shown

            Column {
              id: expandedColumn
              // Own the complete screen-edge rail as part of every row. This keeps
              // pointer delivery inside the delegate instead of depending on an
              // out-of-bounds child to receive the grab.
              x: 0
              y: Shell.Theme.workspaceContentPadding
              width: expandedLayer.width
              spacing: Shell.Theme.workspaceRowGap

              Repeater {
                model: Shell.NiriMsg.workspaceRows

                delegate: Item {
                  id: expandedWorkspace

                  required property int index
                  required property var model

                  readonly property bool matchesOutput:
                      section.matches(expandedWorkspace.model.outputName)
                  readonly property var windowItems: {
                    try {
                      return JSON.parse(expandedWorkspace.model.windowsJson || "[]");
                    } catch (e) {
                      return [];
                    }
                  }
                  readonly property var activeWindowId: model.activeWindowId
                  property int windowStart: 0
                  property var firstWindowId: null

                  onWindowItemsChanged: Qt.callLater(updateWindowStart)
                  onActiveWindowIdChanged: Qt.callLater(updateWindowStart)

                  Connections {
                    target: dragSession
                    function onActiveChanged() {
                      if (!dragSession.active) Qt.callLater(expandedWorkspace.updateWindowStart);
                    }
                  }

                  function updateWindowStart() {
                    if (dragSession.windowDrag) return;
                    const columns = Shell.Theme.workspaceGridColumns;
                    // Preserve the first icon when windows before it close or move.
                    const first = windowItems.findIndex(w => w.winId === firstWindowId);
                    let start = first < 0 ? windowStart : first;
                    const active = windowItems.findIndex(w => w.winId === activeWindowId);
                    if (active >= 0)
                      start = Math.max(active - columns + 1, Math.min(start, active));
                    windowStart = Math.max(0, Math.min(start, windowItems.length - columns));
                    firstWindowId = windowItems[windowStart]?.winId ?? null;
                  }

                  readonly property int carouselSlotCount: Math.max(
                      Shell.Theme.workspaceGridColumns, windowItems.length + 1)
                  readonly property int workspaceNumber:
                      Number(expandedWorkspace.model.sidebarWorkspaceNumber) || 0
                  readonly property bool dragTarget: dragSession.windowDrag
                      && dragSession.destination?.workspaceId === Number(model.workspaceId)
                  readonly property int remainingWindows: windowItems.filter(w =>
                      !dragSession.windowDrag || w.winId !== dragSession.source.windowData.winId).length
                  property real dragOffset: root.rowOffset(Number(model.workspaceId), workspaceNumber, model.outputName)
                  visible: matchesOutput
                  width: expandedColumn.width
                  height: matchesOutput ? Shell.Theme.workspaceControlSize : 0
                  z: dragSession.source?.kind === "workspace"
                      && dragSession.source.workspaceId === Number(model.workspaceId) ? 20 : 0
                  transform: Translate { y: expandedWorkspace.dragOffset }
                  Behavior on dragOffset {
                    enabled: !dragSession.resetting && !dragSession.committing
                        && !(dragSession.held && expandedWorkspace.z === 20)
                    Shell.HoverAnimation { duration: Shell.Theme.workspaceDragSnapDuration }
                  }
                  Rectangle {
                    x: Shell.Theme.workspaceActiveIndicatorInset - expandedLayer.x
                    y: -Shell.Theme.workspaceRowGap / 2
                    width: root.width - Shell.Theme.workspaceActiveIndicatorInset * 2
                    height: Shell.Theme.workspaceRowPitch
                    radius: 10
                    color: expandedWorkspace.model.isActive || expandedWorkspace.dragTarget
                        ? Shell.Theme.workspaceActiveIndicatorColor
                        : Qt.rgba(Shell.Theme.workspaceActiveIndicatorColor.r,
                                  Shell.Theme.workspaceActiveIndicatorColor.g,
                                  Shell.Theme.workspaceActiveIndicatorColor.b, 0)

                    Behavior on color {
                      ColorAnimation {
                        duration: Shell.Theme.sidebarWorkspaceSwitchDuration
                        easing.type: Easing.OutCubic
                      }
                    }
                  }

                  MouseArea {
                    x: -expandedLayer.x
                    y: -Shell.Theme.workspaceRowGap / 2
                    width: Shell.Theme.sidebarCardExpandedWidth
                    height: Shell.Theme.workspaceRowPitch
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusRequested(
                        Number(expandedWorkspace.model.workspaceId))
                  }

                  HoverHandler { id: rowHover; enabled: expandedLayer.enabled }

                  Item {
                    id: windowViewport
                    x: Shell.Theme.lerp(Shell.Theme.workspaceContentPadding, 8, root.widthProgress) - expandedLayer.x
                    width: Shell.Theme.workspaceGridColumns * Shell.Theme.workspaceControlSize
                        + (Shell.Theme.workspaceGridColumns - 1)
                          * Shell.Theme.workspaceControlGap
                    height: parent.height
                    clip: true

                    Item {
                      id: windowCarousel
                      x: -expandedWorkspace.windowStart
                          * Shell.Theme.workspaceControlPitch * (1 - root.widthProgress)
                      width: expandedWorkspace.carouselSlotCount
                          * Shell.Theme.workspaceControlSize
                          + (expandedWorkspace.carouselSlotCount - 1)
                            * Shell.Theme.workspaceControlGap
                      height: parent.height

                      Behavior on x { enabled: root.collapseProgress === 0; Shell.Motion { duration: 220 } }

                      Repeater {
                        // Keep every window instantiated as the displayed range slides.
                        model: expandedWorkspace.carouselSlotCount

                        delegate: Item {
                          id: workspaceSlot

                          required property int index

                          readonly property bool hasWindow:
                              index < expandedWorkspace.windowItems.length
                          readonly property bool addSlot: index === expandedWorkspace.windowItems.length
                          readonly property bool plusRevealed: addSlot && root.collapseProgress === 0
                              && expandedWorkspace.matchesOutput && !dragSession.active && (rowHover.hovered
                                  || (!expandedWorkspace.model.outputHasWindows && expandedWorkspace.model.isCreationRow))
                          readonly property var windowData: hasWindow
                              ? expandedWorkspace.windowItems[index] : ({})
                          readonly property bool emptyWorkspaceActive: index === 0
                              && expandedWorkspace.windowItems.length === 0
                              && expandedWorkspace.model.isActive
                          readonly property int visualIndex: root.windowIndex(Number(expandedWorkspace.model.workspaceId),
                              expandedWorkspace.windowItems, index)
                          readonly property bool translucentDropTarget: Shell.Theme.translucent && expandedWorkspace.dragTarget
                              && visualIndex === dragSession.destination?.slot

                          visible: root.collapseProgress === 0 || (index >= expandedWorkspace.windowStart
                              && index < expandedWorkspace.windowStart + Shell.Theme.workspaceGridColumns)
                          x: visualIndex * Shell.Theme.workspaceControlPitch * (1 - root.widthProgress)
                          width: Shell.Theme.lerp(Shell.Theme.workspaceControlSize,
                              Shell.Theme.workspaceCollapsedControlSize, root.widthProgress)
                          height: width
                          Behavior on x {
                            enabled: root.collapseProgress === 0 && workspaceSlot.hasWindow && !dragSession.resetting && !dragSession.committing
                            Shell.HoverAnimation { duration: Shell.Theme.workspaceDragSnapDuration }
                          }

                          Rectangle {
                            anchors.fill: parent
                            visible: workspaceSlot.emptyWorkspaceActive && !workspaceSlot.translucentDropTarget
                            radius: width / 2
                            color: Shell.Theme.workspaceLauncherActive
                            border.color: Shell.Theme.colors.workspaceActiveRing
                            border.width: Shell.Theme.sidebarStrokeWidth
                            antialiasing: true
                          }

                          Rectangle {
                            anchors.centerIn: parent
                            visible: root.collapseProgress === 0 && !workspaceSlot.hasWindow && !workspaceSlot.emptyWorkspaceActive
                                && (!dragSession.active || Shell.Theme.translucent) && !workspaceSlot.translucentDropTarget
                            width: Shell.Theme.workspacePlaceholderDotSize
                            height: Shell.Theme.workspacePlaceholderDotSize
                            radius: width / 2
                            color: Shell.Theme.workspacePlaceholderColor
                            opacity: workspaceSlot.plusRevealed ? 0 : 1
                            Behavior on opacity { Shell.HoverAnimation {} }
                          }

                          Minimap.WindowIcon {
                            id: windowIcon
                            anchors.fill: parent
                            visible: workspaceSlot.hasWindow
                            opacity: dragSession.windowDrag
                                && dragSession.source.windowData.winId === workspaceSlot.windowData.winId ? 0 : 1
                            controlSize: workspaceSlot.width
                            windowData: workspaceSlot.windowData
                            onActivated: windowId => root.focusWindowRequested(windowId)
                            onDismissed: windowId => root.closeWindowRequested(windowId)

                            DragHandler {
                              id: windowDrag
                              target: null
                              enabled: expandedLayer.enabled && workspaceSlot.hasWindow
                                  && (!dragSession.active || active)
                              acceptedButtons: Qt.LeftButton
                              dragThreshold: 6
                              cursorShape: active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                              onActiveChanged: {
                                if (active) dragSession.begin({ kind: "window",
                                    windowData: Object.assign({}, workspaceSlot.windowData),
                                    slot: workspaceSlot.index,
                                    workspaceId: Number(expandedWorkspace.model.workspaceId) },
                                    windowIcon, centroid.scenePressPosition, centroid.scenePosition);
                                else dragSession.release();
                              }
                              onCentroidChanged: if (active) dragSession.move(centroid.scenePosition)
                              onCanceled: dragSession.cancel()
                            }
                          }

                          Minimap.PlusButton {
                            anchors.fill: parent
                            revealed: workspaceSlot.plusRevealed
                            enabled: expandedLayer.enabled && !dragSession.active
                            onActivated: root.addRequested(Number(expandedWorkspace.model.workspaceId))
                          }
                        }
                      }

                      DropArea {
                        id: windowDrop
                        parent: sectionBody
                        readonly property int workspaceId: Number(expandedWorkspace.model.workspaceId)
                        property int slot: 0
                        readonly property int lastStart: Math.max(0,
                            expandedWorkspace.remainingWindows + 1 - Shell.Theme.workspaceGridColumns)
                        readonly property real viewportX: drag.x - windowViewport.x
                        readonly property int scrollDirection:
                            viewportX < 12 && expandedWorkspace.windowStart > 0 ? -1
                            : viewportX > windowViewport.width - 12 && expandedWorkspace.windowStart < lastStart ? 1 : 0
                        x: 0
                        y: expandedColumn.y + expandedWorkspace.y - Shell.Theme.workspaceRowGap / 2
                        width: expandedWorkspace.width
                        height: Shell.Theme.workspaceRowPitch
                        keys: ["pond-window"]
                        enabled: expandedLayer.enabled && expandedWorkspace.matchesOutput
                        onEntered: { updateSlot(); dragSession.destination = windowDrop; }
                        onPositionChanged: updateSlot()
                        onExited: if (dragSession.held && dragSession.destination === windowDrop) dragSession.destination = null
                        onDropped: drop => drop.acceptProposedAction()
                        function updateSlot() {
                          if (!dragSession.held) return;
                          slot = Math.max(0, Math.min(expandedWorkspace.remainingWindows,
                              Math.floor((drag.x - windowViewport.x - windowCarousel.x + Shell.Theme.workspaceControlGap / 2)
                                         / Shell.Theme.workspaceControlPitch)));
                        }
                        function snapPosition() {
                          return windowViewport.mapToItem(dragSession.parent,
                              (slot - expandedWorkspace.windowStart) * Shell.Theme.workspaceControlPitch, 0);
                        }

                        // Scrolling moves the slots beneath a stationary drag pointer.
                        Connections {
                          target: windowCarousel
                          function onXChanged() { if (windowDrop.containsDrag) windowDrop.updateSlot(); }
                        }
                        Timer {
                          interval: 300
                          repeat: true
                          running: dragSession.held && windowDrop.containsDrag && windowDrop.scrollDirection !== 0
                          onTriggered: {
                            expandedWorkspace.windowStart += windowDrop.scrollDirection;
                            expandedWorkspace.firstWindowId =
                                expandedWorkspace.windowItems[expandedWorkspace.windowStart]?.winId ?? null;
                          }
                        }
                      }

                      Shape {
                        visible: expandedWorkspace.dragTarget
                        x: (dragSession.destination?.slot ?? 0) * Shell.Theme.workspaceControlPitch
                        width: Shell.Theme.workspaceControlSize
                        height: width
                        antialiasing: true
                        Behavior on x { Shell.HoverAnimation { duration: Shell.Theme.workspaceDragSnapDuration } }
                        ShapePath {
                          strokeColor: Shell.Theme.colors.workspaceDropStroke
                          strokeWidth: 1
                          strokeStyle: Shell.Theme.translucent ? ShapePath.SolidLine : ShapePath.DashLine
                          dashPattern: [3, 3]
                          capStyle: ShapePath.RoundCap
                          fillColor: Shell.Theme.workspaceDropFill
                          PathRectangle { x: 0.5; y: 0.5; width: 39; height: 39; radius: 20 }
                        }
                      }
                    }
                  }

                  Item {
                    anchors.verticalCenter: parent.verticalCenter
                    z: 30
                    width: 20
                    height: Shell.Theme.workspaceRowPitch
                    visible: root.workspaceNumbersRevealed && expandedWorkspace.workspaceNumber > 0
                    Rectangle {
                      x: 3
                      anchors.verticalCenter: parent.verticalCenter
                      width: 14
                      height: 20
                      radius: 10
                      color: numberPointer.containsMouse || numberPointer.pressed
                          || (Shell.Theme.translucent && dragSession.active && dragSession.windowDrag)
                          ? Shell.Theme.workspaceNumberDragBackground : Shell.Theme.workspaceNumberBackground
                      antialiasing: true
                      Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                      Text {
                        anchors.fill: parent
                        visible: !numberPointer.containsMouse && !workspaceDrag.active
                        text: expandedWorkspace.workspaceNumber
                        color: Shell.Theme.colors.workspaceNumberText
                        font.family: Shell.Theme.plexFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: 11
                        font.letterSpacing: 0.11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                      }
                      Image {
                        anchors.centerIn: parent
                        width: 2
                        height: 10
                        visible: numberPointer.containsMouse || workspaceDrag.active
                        source: "../assets/navigation/drag-handle.svg"
                      }
                    }
                    MouseArea {
                      id: numberPointer
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: workspaceDrag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                      onClicked: root.focusRequested(Number(expandedWorkspace.model.workspaceId))
                    }
                    DragHandler {
                      id: workspaceDrag
                      target: null
                      enabled: expandedLayer.enabled && (!dragSession.active || active)
                      acceptedButtons: Qt.LeftButton
                      dragThreshold: 6
                      xAxis.enabled: false
                      onActiveChanged: {
                        if (active) dragSession.begin({ kind: "workspace",
                            workspaceId: Number(expandedWorkspace.model.workspaceId),
                            number: expandedWorkspace.workspaceNumber,
                            count: section.numberedWorkspaceCount(),
                            outputName: expandedWorkspace.model.outputName }, expandedWorkspace,
                            centroid.scenePressPosition, centroid.scenePosition);
                        else dragSession.release();
                      }
                      onCentroidChanged: if (active) dragSession.move(centroid.scenePosition)
                      onCanceled: dragSession.cancel()
                    }
                  }

                  DropArea {
                    id: workspaceDrop
                    parent: sectionBody
                    readonly property int workspaceId: Number(expandedWorkspace.model.workspaceId)
                    readonly property int number: expandedWorkspace.workspaceNumber
                    x: 0
                    y: expandedColumn.y + expandedWorkspace.y - Shell.Theme.workspaceRowGap / 2
                    width: 20
                    height: Shell.Theme.workspaceRowPitch
                    keys: ["pond-workspace"]
                    enabled: expandedLayer.enabled && number > 0 && expandedWorkspace.matchesOutput
                    onEntered: dragSession.destination = workspaceDrop
                    onExited: if (dragSession.held && dragSession.destination === workspaceDrop) dragSession.destination = null
                    onDropped: drop => drop.acceptProposedAction()
                    function snapPosition() {
                      return expandedColumn.mapToItem(dragSession.parent, 0, expandedWorkspace.y);
                    }
                  }
                }
              }
            }

            Column {
              visible: root.collapseProgress === 0
              x: Shell.Theme.workspaceContentPadding - expandedLayer.x
              y: Shell.Theme.workspaceContentPadding
                  + section.visibleRowCount * Shell.Theme.workspaceRowPitch
              spacing: Shell.Theme.workspaceRowGap

              Repeater {
                model: Math.max(0, section.renderedRowCount
                                - section.visibleRowCount)

                delegate: Row {
                  required property int index
                  spacing: Shell.Theme.workspaceControlGap

                  Repeater {
                    model: Shell.Theme.workspaceGridColumns

                    delegate: Item {
                      required property int index
                      width: Shell.Theme.workspaceControlSize
                      height: Shell.Theme.workspaceControlSize

                      Rectangle {
                        anchors.centerIn: parent
                        width: Shell.Theme.workspacePlaceholderDotSize
                        height: Shell.Theme.workspacePlaceholderDotSize
                        radius: width / 2
                        color: Shell.Theme.workspacePlaceholderColor
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  Flickable {
    id: collapsedLayer
    width: Shell.Theme.sidebarCardCollapsedWidth
    height: root.height
    contentHeight: collapsedColumn.height
    boundsBehavior: Flickable.StopAtBounds
    interactive: root.maximumHeight < root.naturalHeight
    opacity: root.collapsedOpacity
    visible: opacity > 0.001
    enabled: root.collapseProgress >= 0.56
    onHeightChanged: reveal()
    onInteractiveChanged: reveal()
    function reveal() {
      const row = collapsedColumn.children.find(row => row.active && row.matchesOutput);
      if (interactive && row)
        contentY = Math.round(Math.min(row.y, Math.max(contentY, row.y + row.height - height)));
    }
    Shell.ScrollWheel { view: collapsedLayer }
    layer.enabled: interactive
    layer.smooth: true
    layer.effect: MultiEffect {
      autoPaddingEnabled: false
      maskEnabled: true
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
      maskSource: ShaderEffectSource {
        sourceItem: Item {
          width: collapsedLayer.width; height: collapsedLayer.height
          Rectangle { anchors.fill: parent; anchors.margins: 1; radius: root.radius - 1; antialiasing: true }
        }
      }
    }

    Column {
      id: collapsedColumn
      y: Shell.Theme.lerp(Shell.Theme.workspaceContentPadding, 4, root.heightProgress)
      width: Shell.Theme.sidebarCardCollapsedWidth
      onPositioningComplete: collapsedLayer.reveal()

      Repeater {
        model: Shell.NiriMsg.workspaceRows

        delegate: Item {
          id: collapsedWorkspace

          required property var model

          readonly property bool matchesOutput: collapsedWorkspace.model.outputName === ""
              || !root.screen
              || collapsedWorkspace.model.outputName === root.screen.name
          readonly property bool active: !!collapsedWorkspace.model.isActive
          readonly property int workspaceNumber:
              Number(collapsedWorkspace.model.sidebarWorkspaceNumber) || 0
          readonly property int displayNumber: workspaceNumber > 0
              ? workspaceNumber
              : (Number(collapsedWorkspace.model.sidebarRowOrdinal) || 0) + 1
          readonly property var windowItems: {
            try {
              return JSON.parse(collapsedWorkspace.model.windowsJson || "[]");
            } catch (e) {
              return [];
            }
          }
          readonly property int activeHeight:
              Shell.Theme.workspaceCollapsedHeaderHeight
              + windowItems.length * Shell.Theme.workspaceCollapsedControlPitch
              - (windowItems.length > 0 ? Shell.Theme.workspaceCollapsedControlGap : 0)
              + 4

          visible: matchesOutput
          width: Shell.Theme.sidebarCardCollapsedWidth
          property real targetHeight: !matchesOutput ? 0
              : (active && windowItems.length > 0 ? activeHeight : 41) + Shell.Theme.workspaceCollapsedControlGap
          height: matchesOutput ? Shell.Theme.lerp(Shell.Theme.workspaceRowPitch,
              targetHeight, root.heightProgress) : 0

          onActiveChanged: collapsedLayer.reveal()

          Behavior on targetHeight {
            enabled: root.collapseProgress === 1
            NumberAnimation {
              duration: Shell.Theme.sidebarWorkspaceSwitchDuration
              easing.type: Easing.OutCubic
            }
          }

          Rectangle {
            x: 4
            width: parent.width - 8
            height: Math.max(0, parent.height - Shell.Theme.workspaceCollapsedControlGap)
            radius: 12
            color: Shell.Theme.colors.workspaceCollapsedActive
            opacity: collapsedWorkspace.active || collapsedRowPointer.containsMouse ? 1 : 0

            Behavior on opacity {
              NumberAnimation {
                duration: Shell.Theme.sidebarWorkspaceSwitchDuration
                easing.type: Easing.OutCubic
              }
            }
          }

          MouseArea {
            id: collapsedRowPointer
            y: -4
            width: parent.width
            height: parent.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.focusRequested(
                Number(collapsedWorkspace.model.workspaceId))
          }

          FontMetrics {
            id: collapsedNumberMetrics
            font: collapsedNumber.font
          }

          Text {
            id: collapsedNumber
            readonly property real contentHeight: collapsedNumberMetrics.capitalHeight
                + (windowDots.visible ? 8 : 0)
            x: 0
            y: (41 - contentHeight) / 2
                + collapsedNumberMetrics.capitalHeight - baselineOffset
            width: parent.width
            text: collapsedWorkspace.displayNumber < 10
                ? "0" + collapsedWorkspace.displayNumber
                : String(collapsedWorkspace.displayNumber)
            color: Shell.Theme.sidebarForeground
            opacity: collapsedWorkspace.active
                ? 1.0 : 0.5
            font.family: Shell.Theme.plexFontFamily
            font.weight: Font.Normal
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter

            Behavior on opacity {
              NumberAnimation {
                duration: Shell.Theme.sidebarWorkspaceSwitchDuration
                easing.type: Easing.OutCubic
              }
            }
          }

          Item {
            visible: collapsedWorkspace.active
            anchors.horizontalCenter: parent.horizontalCenter
            y: Shell.Theme.workspaceCollapsedHeaderHeight * root.heightProgress
            width: Shell.Theme.workspaceCollapsedControlSize
            height: Math.max(0, collapsedWorkspace.windowItems.length
                * Shell.Theme.workspaceCollapsedControlPitch - Shell.Theme.workspaceCollapsedControlGap)

            Repeater {
              // Keep delegates alive when focus, title or activity changes.
              // An array model destroys them on every new JSON snapshot.
              model: collapsedWorkspace.windowItems.length

              delegate: Minimap.WindowIcon {
                required property int index
                y: index * Shell.Theme.workspaceCollapsedControlPitch * root.heightProgress
                controlSize: Shell.Theme.workspaceCollapsedControlSize
                windowData: collapsedWorkspace.windowItems[index] || ({})
                onActivated: windowId => root.focusWindowRequested(windowId)
                onDismissed: windowId => root.closeWindowRequested(windowId)
              }
            }
          }

          Row {
            id: windowDots
            visible: !collapsedWorkspace.active
                && collapsedWorkspace.windowItems.length > 0
            y: collapsedNumber.y + collapsedNumber.baselineOffset + 4
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 2

            Repeater {
              model: Math.min(4, collapsedWorkspace.windowItems.length)

              delegate: Rectangle {
                required property int index
                readonly property string iconUrl: Quickshell.iconPath(
                    collapsedWorkspace.windowItems[index].iconName, "application-x-executable")
                width: 4
                height: 4
                radius: 2
                antialiasing: true
                readonly property string dotState: collapsedWorkspace.windowItems[index].dotState || ""
                color: dotState === "working" ? "#CBA6F7" : dotState === "unread" ? "#FF9F67"
                    : dotState === "read" ? "#CBE25B" : root.iconColors[iconUrl] ?? "white"
                onIconUrlChanged: root.requestIconColor(iconUrl)
                Component.onCompleted: root.requestIconColor(iconUrl)
              }
            }
          }

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - Shell.Theme.workspaceCollapsedControlGap / 2 - height / 2
            width: 16
            height: 1
            color: Shell.Theme.sidebarDivider
            visible: collapsedWorkspace.y + collapsedWorkspace.height < collapsedColumn.height - 0.5
          }
        }
      }
    }
  }
}
