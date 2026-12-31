import qs.calendar as Calendar

Calendar.Clock {
  signal popupRequested(string name)
  onClicked: popupRequested("calendar")
  onBatteryClicked: popupRequested("battery")
}
