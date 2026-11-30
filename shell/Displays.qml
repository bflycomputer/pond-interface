pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  property var savedSidebars: ({})
  readonly property var names: Quickshell.screens.map(screen => screen.name).sort()
  readonly property string primary: names[0] ?? ""
  readonly property var order: names.filter(name => name === primary).concat(names.filter(name => name !== primary))
  readonly property var sidebars: {
    const enabled = order.filter(name => savedSidebars[name] ?? name === primary);
    return enabled.length ? enabled : order.slice(0, 1);
  }

  function number(name) { return order.indexOf(name) + 1; }
  function hasSidebar(name) { return sidebars.includes(name); }
  function sidebarFor(name) { return hasSidebar(name) ? name : sidebars[0] ?? ""; }
  function setSidebar(name, enabled) {
    const current = {};
    for (const output of names) current[output] = hasSidebar(output);
    savedSidebars = Object.assign({}, savedSidebars, current, {[name]: enabled});
    file.setText(JSON.stringify(savedSidebars) + "\n");
  }

  FileView {
    id: file
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/pond-interface/sidebars.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try { root.savedSidebars = JSON.parse(text()) || {}; }
      catch (e) { console.warn("Displays:", e); }
    }
  }
}
