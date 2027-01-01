pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "." as Customization
import ".." as Settings
import "../system" as System
import "../../modules" as Modules
import "../.." as Shell

Settings.Modal {
  id: root
  required property var screen
  readonly property string key: Modules.State.editing
  readonly property var module: Modules.State.installed[key]
  readonly property var values: Modules.State.optionsFor(key)
  readonly property bool added: Modules.State.order.includes(key)
  property bool changed: false
  property var savedOptions
  property alias action: membership
  implicitWidth: 800
  bodyTop: 0
  roundedContent: true
  contentHeight: Math.min(600, availableHeight)
  onBackRequested: leave()
  Keys.onEscapePressed: leave()
  Component.onCompleted: savedOptions = Modules.State.options
  Component.onDestruction: if (!added) Modules.State.options = savedOptions

  function leave() {
    Settings.State.back();
    if (changed && Settings.State.page === "modules") Settings.State.back();
  }

  Item {
    width: 400; height: root.height
    Grid {
      x: 18; y: (parent.height - height) / 2 + 16
      columns: 11; spacing: 32
      Repeater {
        model: 11 * Math.floor(root.height / 36)
        Rectangle { width: 4; height: 4; radius: 2; color: "#0fffffff" }
      }
    }
    Modules.Module {
      anchors.centerIn: parent
      width: Shell.Theme.sidebarCardExpandedWidth
      scale: Math.min(2, (root.height - 48) / height)
      key: root.key
      screen: root.screen
      collapseProgress: 0
      previewFits: true
    }
    MouseArea { anchors.fill: parent }
    Rectangle { x: 399; width: 1; height: parent.height; color: "#1affffff" }
  }

  Item {
    x: 400; width: 400; height: root.height
    Text {
      x: 32; y: 36 - height / 2
      width: parent.width - 64; elide: Text.ElideRight
      text: root.module.title ?? root.key
      color: Shell.Theme.colors.text
      font.family: Shell.Theme.titleFontFamily; font.pixelSize: 20
    }
    Text {
      x: 32; y: 59.5 - height / 2
      width: parent.width - 64; elide: Text.ElideRight
      text: root.module.description ?? ""
      color: Shell.Theme.colors.text; opacity: 0.5
      font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
    }
    Flickable {
      id: view
      y: 79; width: parent.width; height: parent.height - y
      contentHeight: fields.height + 35
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height
      Shell.ScrollWheel { view: view }
      Column {
        id: fields
        x: 32; y: 13
        Repeater {
          model: root.module.options ?? []
          Column {
            id: option
            required property var modelData
            required property int index
            readonly property bool first: index === 0 || root.module.options[index - 1].group !== modelData.group
            visible: Modules.State.applies(modelData, root.values)
            topPadding: index === 0 ? 0 : first ? 32 : 8
            Text {
              visible: option.first
              height: 28
              text: option.modelData.group ?? ""
              color: Shell.Theme.colors.text; opacity: 0.7
              font.family: Shell.Theme.fontFamily; font.pixelSize: 15
            }
            Loader {
              readonly property var field: option.modelData
              sourceComponent: ({toggle: toggle, switch: segments, tiles: tiles})[field.type]
            }
          }
        }
      }
    }
  }

  overlay: Customization.Button {
    id: membership
    readonly property Region blurRegion: Region {
      item: root.added && root.blurRegion.item ? membership : null
      radius: membership.radius
    }
    anchors.horizontalCenter: parent.horizontalCenter
    y: root.height + 32
    width: 251; height: 56; radius: 28
    color: root.added ? "#8056575e" : "transparent"
    accented: !root.added
    Accessible.name: label.text
    onClicked: {
      root.changed = true;
      if (root.added) root.savedOptions = Modules.State.options;
      Modules.State.toggle(root.key);
    }
    Text {
      id: label
      anchors.centerIn: parent
      text: root.added ? "Remove" : "Add"
      color: membership.ink
      font.family: Shell.Theme.fontFamily; font.pixelSize: 17; font.weight: Font.Medium; font.letterSpacing: 0.17
    }
  }

  Component {
    id: toggle
    Settings.Field {
      readonly property var field: parent.field
      width: 336
      title: field.title; toggle: true
      checked: root.values[field.name]
      onToggled: checked => Modules.State.setOption(root.key, field.name, checked)
    }
  }
  Component {
    id: tiles
    Customization.Tiles {
      readonly property var field: parent.field
      x: -32
      items: field.items
      folder: root.module.component.replace(/[^/]*$/, "")
      current: root.values[field.name]
      wide: field.wide ?? false; preview: field.preview ?? ""
      onSelected: value => Modules.State.setOption(root.key, field.name, value)
    }
  }
  Component {
    id: segments
    Rectangle {
      id: row
      readonly property var field: parent.field
      width: 336; height: 51; radius: 12
      color: Shell.Theme.colors.settingsRow
      Text {
        x: 20; anchors.verticalCenter: parent.verticalCenter
        text: row.field.title; color: Shell.Theme.colors.text; opacity: 0.7
        font.family: Shell.Theme.fontFamily; font.pixelSize: 15
      }
      Settings.Switcher {
        anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
        framed: false; radius: 6
        model: row.field.items.map((item, index) => ({key: item.value, label: item.label, width: index ? 84 : 80}))
        current: root.values[row.field.name] || (System.DateTime.hour24 ? "24" : "12")
        onSelected: key => Modules.State.setOption(root.key, row.field.name, key)
      }
    }
  }
}
