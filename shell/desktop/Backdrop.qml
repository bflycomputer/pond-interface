import Quickshell
import Quickshell.Wayland
import ".." as Shell
import "../settings/appearance" as Appearance
import Pond.Wallpaper as Wallpaper

// Covers the windows with the wallpaper while the desktop is being arranged.
Wallpaper.Window {
  custom: Appearance.State.wallpaperMode === "custom"
  dimmed: Shell.Theme.translucent
  imageSource: Appearance.State.wallpaperUrl
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.namespace: "pond-desktop-backdrop"
}
