import qs.calendar as Calendar

Calendar.Clock {
  id: root
  showsSeconds: options.secondHand
  badge: Ring { width: 20; color: root.options.color; hole: 0 }
  face: Dial { options: root.options; now: root.previewTime; time: root.time; period: root.period }
}
