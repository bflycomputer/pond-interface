pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which screen edge the sidebar lives on, whether it hides until hovered,
// and whether it is expanded or compact (Super+B).
Singleton {
  id: root
  readonly property var positions: ["top", "right", "left", "bottom"]
  property string position: "left"
  property bool autohide: true
  property bool expanded: true
  readonly property bool horizontal: position === "top" || position === "bottom"
  readonly property bool mirrored: position === "right"
  readonly property bool atBottom: position === "bottom"
  readonly property int barHeight: 48
  // Screen space the collapsed bar permanently takes, used to center feedback.
  readonly property int reserved: Theme.sidebarOuterMargin + Theme.sidebarCardCollapsedWidth
  readonly property int centerShift: autohide || horizontal ? 0 : mirrored ? -reserved : reserved
  readonly property int bottomInset: atBottom ? reserved : 0
  signal revealRequested(string outputName)
  readonly property string label: position.charAt(0).toUpperCase() + position.slice(1)

  function setPosition(value) {
    if (!positions.includes(value)) return;
    position = value;
    save();
  }
  function setAutohide(value) {
    autohide = value;
    save();
  }
  function setExpanded(value) {
    if (expanded === value) return;
    expanded = value;
    save();
  }
  function toggleExpanded() { setExpanded(!expanded); }
  function save() {
    file.setText(JSON.stringify({position: position, autohide: autohide, expanded: expanded}) + "\n");
  }

  FileView {
    id: file
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/pond-interface/sidebar.json"
    printErrors: false
    blockLoading: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        const saved = JSON.parse(text());
        if (root.positions.includes(saved.position)) root.position = saved.position;
        if (typeof saved.autohide === "boolean") root.autohide = saved.autohide;
        if (typeof saved.expanded === "boolean") root.expanded = saved.expanded;
      } catch (e) { console.warn("Sidebar placement:", e); }
    }
  }
}
