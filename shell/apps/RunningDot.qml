import QtQuick
import ".." as Shell

// Marks an app that has an open window.
Rectangle {
  required property var entry
  width: 4; height: 4; radius: 2
  color: Shell.Theme.colors.text
  opacity: Shell.NiriMsg.appWindows(entry).length > 0 ? 0.9 : 0
  Behavior on opacity { Shell.HoverAnimation {} }
}
