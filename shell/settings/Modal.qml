import QtQuick
import QtQuick.Effects
import Quickshell
import "." as Settings
import ".." as Shell

// Centered settings page with a fixed header and scrolling body.
Rectangle {
  id: root
  default property alias content: body.contentItem.data
  property string title
  property real titleX: 30
  property real bodyTop: 82
  property real titleOpacity: 1
  property string closeLabel: "Back to settings"
  property alias overlay: overlays.data
  property alias scrollItem: body
  property real contentHeight: 0
  property real footerHeight: 0
  property real availableHeight: 900
  property bool roundedContent: false
  property bool showOutline: true
  property Gradient fill: Shell.PanelStyle.modalGradient
  property real closeButtonY: -13
  signal backRequested
  implicitWidth: 580
  // Accordion heights already animate. Follow them directly so the shell and
  // hit targets stay in step instead of starting another animation each frame.
  implicitHeight: Math.min(contentHeight + bodyTop + footerHeight, availableHeight)
  radius: 32
  color: fill ? "transparent" : Shell.Theme.colors.modalSurface
  readonly property Region blurRegion: Region {
    item: root.enabled && root.parent?.opacity > Shell.PanelStyle.blurRevealOpacity
        && root.color.a < 1 ? root : null
    radius: root.radius
  }
  onScaleChanged: blurRegion.changed()

  Shell.GradientFill { fill: root.fill }
  // Stop dialog clicks from reaching the outside-dismiss area.
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton }
  Text {
    x: root.titleX; y: 20
    text: root.title
    opacity: root.titleOpacity
    color: Shell.Theme.colors.text
    font.family: Shell.Theme.titleFontFamily
    font.pixelSize: 32
    font.letterSpacing: -0.64
  }
  Flickable {
    id: body
    objectName: "settingsModalScroll"
    x: 0; y: root.bodyTop
    width: parent.width
    height: Math.max(0, parent.height - y - root.footerHeight)
    contentHeight: root.contentHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    Shell.ScrollWheel { view: body }
    layer.enabled: root.roundedContent
    layer.smooth: true
    layer.effect: MultiEffect {
      autoPaddingEnabled: false
      maskEnabled: true
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
      maskSource: ShaderEffectSource {
        sourceItem: Rectangle {
          width: body.width; height: body.height
          radius: root.radius
          color: Shell.Theme.colors.text
          antialiasing: true
        }
      }
    }
  }
  Shell.PanelBorder {
    radius: root.radius
    color: Shell.PanelStyle.modalBorder
    visible: Shell.Theme.translucent && root.showOutline
    z: 4
  }
  Item { id: overlays; anchors.fill: parent; z: 6 }
  Shell.PanelCloseButton {
    objectName: "settingsModalClose"
    x: parent.width - 20; y: root.closeButtonY; z: 5
    Accessible.role: Accessible.Button
    Accessible.name: root.closeLabel
    activeFocusOnTab: true
    Keys.onReturnPressed: root.backRequested()
    Keys.onSpacePressed: root.backRequested()
    onClicked: root.backRequested()
  }
}
