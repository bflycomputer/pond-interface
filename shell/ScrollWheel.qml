import QtQuick

// Qt drops unfinished wheel movement on every event, so high-resolution wheels barely scroll.
WheelHandler {
  id: root
  required property Flickable view
  readonly property real step: Qt.styleHints.wheelScrollLines * 20
  property real goal
  parent: view
  // niri makes Qt report mice as touchpads, so only the scroll phase tells them apart.
  acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
  target: null
  enabled: view.interactive
  onWheel: event => {
    view.cancelFlick();
    if (event.phase !== Qt.NoScrollPhase) {
      motion.stop();
      view.contentY = clamp(view.contentY - event.pixelDelta.y);
      return;
    }
    const ratio = view.Screen.devicePixelRatio;
    // Carry over what pixel rounding lost, or small steps scroll further down than up.
    const start = motion.running || Math.abs(goal - view.contentY) < 1 ? goal : view.contentY;
    goal = clamp(start - event.angleDelta.y / 120 * step);
    const end = Math.round(goal * ratio) / ratio;
    motion.stop();
    motion.from = view.contentY;
    motion.to = end;
    motion.duration = Math.max(50, Math.min(200, Math.abs(end - view.contentY) / step * 200));
    motion.start();
  }

  function clamp(y) {
    const minimum = view.originY - view.topMargin;
    const maximum = Math.max(minimum, view.originY + view.contentHeight - view.height + view.bottomMargin);
    return Math.max(minimum, Math.min(maximum, y));
  }

  readonly property Connections dragConnection: Connections {
    target: root.view
    function onDraggingChanged() { if (root.view.dragging) root.motion.stop(); }
  }

  readonly property NumberAnimation motion: NumberAnimation {
    target: root.view
    property: "contentY"
    easing.type: Easing.OutCubic
    onFinished: root.view.returnToBounds()
  }
}
