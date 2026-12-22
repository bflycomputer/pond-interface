import QtQuick
import ".." as Settings
import "../../updates" as Updates

Settings.Modal {
  id: root
  objectName: "updatesPanel"
  title: "Updates"; closeLabel: "Back to System"; bodyTop: 92
  contentHeight: fields.height + 30
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: Settings.State.back()
  Component.onCompleted: Updates.State.refreshBackground()
  Column {
    id: fields
    x: 30; width: root.width - 60; spacing: 8
    Settings.Field {
      objectName: "updatesBackground"
      width: parent.width; toggle: true
      title: "Download updates in the background"; checked: Updates.State.background
      onToggled: checked => Updates.State.setBackground(checked)
    }
  }
}
