import qs.calendar as Calendar

Calendar.Clock {
  id: root
  signal popupRequested(string name)
  onClicked: popupRequested("calendar")
  showsSeconds: options.secondHand
  face: Dial { options: root.options; now: root.previewTime }
}
