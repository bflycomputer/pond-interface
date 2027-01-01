import QtQuick
import qs as Shell

Text {
  property string value
  property date now: new Date()
  visible: value === "date"
  width: 156; height: 18
  horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
  text: Qt.formatDate(now, "ddd, MMM d")
  color: Shell.Theme.sidebarForeground
  font.family: Shell.Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
}
