import QtQuick
import "." as Calendar
import ".." as Shell

Shell.PopupWindow {
  name: "calendar"
  onVisibleChanged: if (visible) calendar.goToday()

  Calendar.Card {
    id: calendar
    Keys.onPressed: event => {
      if (event.key === Qt.Key_PageUp) moveMonth(-1);
      else if (event.key === Qt.Key_PageDown) moveMonth(1);
      else if (event.key === Qt.Key_Home) goToday();
      else return;
      event.accepted = true;
    }
  }
}
