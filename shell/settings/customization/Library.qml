pragma ComponentBehavior: Bound
import QtQuick
import ".." as Settings
import "../../modules" as Modules
import "../.." as Shell

Settings.Modal {
  id: root
  required property var screen
  readonly property var installed: Modules.State.installed
  implicitWidth: 628
  bodyTop: 0
  roundedContent: true
  contentHeight: collection.y + collection.height + 30
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: Settings.State.back()

  Text {
    x: 40; y: 28
    text: "Add a module"
    color: Shell.Theme.colors.text
    font.family: Shell.Theme.titleFontFamily; font.pixelSize: 32; font.letterSpacing: -0.64
  }
  Text {
    x: 40; y: 77
    text: "Choose a module to customize it and add it to your sidebar."
    color: Shell.Theme.colors.text; opacity: 0.5
    font.family: Shell.Theme.fontFamily; font.pixelSize: 15; font.weight: Font.Medium
  }
  Column {
    id: collection
    x: 40; y: 143
    spacing: 24
    Repeater {
      model: Array.from(new Set(Object.values(root.installed).map(({section}) => section ?? "Utility"))).filter(name => name !== "Utility").concat("Utility")
      Item {
        id: section
        required property string modelData
        width: root.width - 80; height: grid.y + grid.height
        Text {
          y: 7 - height / 2
          text: section.modelData
          color: Shell.Theme.colors.text
          font.family: Shell.Theme.titleFontFamily; font.pixelSize: 20
        }
        Grid {
          id: grid
          y: 36
          columns: 3; columnSpacing: 40; rowSpacing: 12
          Repeater {
            model: Object.keys(root.installed).filter(key => (root.installed[key].section ?? "Utility") === section.modelData)
            Item {
              id: choice
              required property string modelData
              readonly property bool highlighted: mouse.containsMouse || activeFocus
              function open() {
                Modules.State.editing = modelData;
                Settings.State.openPage("module");
              }
              width: 156; height: sample.height + 42
              activeFocusOnTab: true
              Accessible.role: Accessible.Button
              Accessible.name: `${title.text}, ${summary.text}` + (Modules.State.order.includes(modelData) ? ", in sidebar" : "")
              Accessible.onPressAction: open()
              Keys.onReturnPressed: open()
              Keys.onSpacePressed: open()
              onActiveFocusChanged: {
                if (!activeFocus) return;
                const view = root.scrollItem, top = mapToItem(view.contentItem, 0, 0).y;
                view.contentY = Math.max(top + height - view.height, Math.min(view.contentY, top));
              }
              Item {
                id: sample
                y: choice.highlighted ? -2 : 0
                width: 156; height: preview.height
                Behavior on y { Shell.HoverAnimation {} }
                Shell.Shadow {
                  anchors.fill: parent
                  opacity: choice.highlighted ? 1 : 0
                  cornerRadius: 12
                  shadows: [{x: 0, y: 8, blur: 17, alpha: 0.4}]
                  Rectangle { anchors.fill: parent; radius: 12; color: "#55000000" }
                  Behavior on opacity { Shell.HoverAnimation {} }
                }
                Modules.Module {
                  id: preview
                  width: parent.width
                  enabled: false
                  key: choice.modelData
                  screen: root.screen
                  collapseProgress: 0
                  previewFits: true
                }
                Rectangle {
                  anchors { fill: parent; margins: -4 }
                  visible: choice.activeFocus
                  radius: 16; color: "transparent"
                  border { width: 2; color: Shell.PanelStyle.accent }
                }
              }
              Column {
                y: sample.height + (choice.highlighted ? 5 : 2)
                width: parent.width
                opacity: choice.highlighted ? 1 : 0
                Behavior on y { Shell.HoverAnimation {} }
                Behavior on opacity { Shell.HoverAnimation {} }
                Text {
                  id: title
                  width: parent.width; height: 17; elide: Text.ElideRight
                  horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                  text: Modules.State.title(choice.modelData)
                  color: Shell.Theme.colors.text
                  font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                }
                Text {
                  id: summary
                  width: parent.width; height: 17
                  horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                  text: Modules.State.summary(choice.modelData)
                  color: Shell.Theme.colors.text; opacity: 0.7
                  font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                }
              }
              MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: choice.open()
              }
            }
          }
        }
      }
    }
  }

  overlay: Settings.ModalScrollBar { view: root.scrollItem }
}
