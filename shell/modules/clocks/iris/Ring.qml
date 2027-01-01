import QtQuick
import QtQuick.Shapes

Shape {
  id: root
  required property string color
  property real hole: 0.705
  readonly property var paint: ({
    glacier: {angle: 30, reach: 0.46, stops: [[0, "#d9d9d9"], [1, "#8bb9eb"]]},
    sunset: {angle: 0, reach: 0.5, stops: [[0, "#333754"], [0.55, "#8c6f76"], [1, "#cf9980"]]},
    twilight: {angle: 30, reach: 0.5, stops: [[0, "#02030a"], [0.603, "#182049"], [0.809, "#ac91a4"], [1, "#8bb9eb"]]}
  })[color]
  function stop(index) { return paint.stops[index] ?? paint.stops[paint.stops.length - 1]; }
  width: 100; height: width
  rotation: paint.angle
  preferredRendererType: Shape.CurveRenderer

  ShapePath {
    strokeWidth: -1
    fillGradient: LinearGradient {
      y1: root.height * (0.5 - root.paint.reach); y2: root.height * (0.5 + root.paint.reach)
      GradientStop { position: root.stop(0)[0]; color: root.stop(0)[1] }
      GradientStop { position: root.stop(1)[0]; color: root.stop(1)[1] }
      GradientStop { position: root.stop(2)[0]; color: root.stop(2)[1] }
      GradientStop { position: root.stop(3)[0]; color: root.stop(3)[1] }
    }
    PathAngleArc { centerX: root.width / 2; centerY: centerX; radiusX: centerX; radiusY: centerX; sweepAngle: 360 }
    PathAngleArc { centerX: root.width / 2; centerY: centerX; radiusX: centerX * root.hole; radiusY: radiusX; sweepAngle: 360 }
  }
}
