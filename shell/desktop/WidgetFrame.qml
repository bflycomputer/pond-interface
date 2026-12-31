import QtQuick
import ".." as Shell
import "." as Desktop

// A widget's themed card. The type's contents fill it.
Shell.Card {
  id: root
  required property var widget
  property bool interactive: true
  readonly property var info: Desktop.State.typeOf(widget.type)
  onXChanged: blurRegion.changed()
  onYChanged: blurRegion.changed()
  Component.onCompleted: contents.setSource(info.source, { widget: root.widget })
  onWidgetChanged: if (contents.item) contents.item.widget = widget
  Loader {
    id: contents
    anchors.fill: parent
    enabled: root.interactive
  }
}
