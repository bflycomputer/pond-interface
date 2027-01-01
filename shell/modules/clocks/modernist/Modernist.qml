import qs.calendar as Calendar

Calendar.Clock {
  id: root
  showsSeconds: options.secondHand
  face: Dial { options: root.options; now: root.previewTime }
}
