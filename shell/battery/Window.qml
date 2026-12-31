import "." as Battery
import ".." as Shell

Shell.PopupWindow {
  name: "battery"
  Battery.Card {}
}
