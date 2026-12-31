pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".." as Shell

// Apps pinned to the sidebar, in the order they were pinned.
Singleton {
  id: root
  property var pinnedIds: []
  // Terminal programs are left out: DesktopEntry.execute() does not open one.
  readonly property var available: DesktopEntries.applications.values
      .filter(entry => !entry.runInTerminal && entry.command.length > 0)
      .sort((a, b) => a.name.localeCompare(b.name))
  readonly property var pinned: pinnedIds
      .map(id => available.find(entry => entry.id === id)).filter(Boolean)

  function isPinned(id) { return pinnedIds.includes(id); }
  function toggle(id) {
    pinnedIds = isPinned(id) ? pinnedIds.filter(pinned => pinned !== id) : pinnedIds.concat(id);
    file.setText(JSON.stringify(pinnedIds) + "\n");
  }
  function iconSource(entry) { return Shell.NiriMsg.iconSource(entry.icon); }
  function search(query) {
    const wanted = query.trim().toLowerCase();
    if (!wanted) return available;
    const matches = available.filter(entry => [entry.name, entry.genericName, ...entry.keywords]
        .some(text => String(text || "").toLowerCase().includes(wanted)));
    const rank = entry => entry.name.toLowerCase().startsWith(wanted) ? 0
        : entry.name.toLowerCase().includes(wanted) ? 1 : 2;
    return matches.sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));
  }

  FileView {
    id: file
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/pond-interface/pinned-apps.json"
    printErrors: false
    blockLoading: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        const saved = JSON.parse(text());
        if (Array.isArray(saved)) root.pinnedIds = saved.filter(id => typeof id === "string");
      } catch (e) { console.warn("Pinned apps:", e); }
    }
  }
}
