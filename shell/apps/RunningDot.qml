import QtQuick
import ".." as Shell

// Marks an app that has an open window: anywhere, unless told otherwise.
Rectangle {
  property var entry: null
  property bool running: !!entry && Shell.NiriMsg.appWindows(entry).length > 0
  width: 4; height: 4; radius: 2
  color: Shell.Theme.colors.text
  opacity: running ? 0.9 : 0
  Behavior on opacity { Shell.HoverAnimation {} }
}
