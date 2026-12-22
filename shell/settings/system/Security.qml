import QtQuick
import "." as System
import ".." as Settings

Settings.Modal {
  id: root
  objectName: "securityPanel"
  title: "Password & Fingerprints"; closeLabel: "Back to System"; bodyTop: 92
  contentHeight: fields.height + 30
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: Settings.State.back()
  Column {
    id: fields
    x: 30; width: root.width - 60; spacing: 8
    Settings.Field {
      objectName: "securityPassword"
      width: parent.width; navigation: true
      title: "Change password"
      onClicked: Settings.State.openPage("password")
    }
    Settings.Field {
      objectName: "securityFingerprints"
      width: parent.width; navigation: true
      title: "Fingerprints"; value: System.Reader.fingers.length
      onClicked: Settings.State.openPage("fingerprints")
    }
  }
}
