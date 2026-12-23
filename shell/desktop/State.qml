pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Desktop widgets and where they sit. Positions and sizes are in grid cells.
Singleton {
  id: root
  property var widgets: []
  // Output whose desktop is being arranged, and the widget whose apps are being chosen.
  property string editingOutput: ""
  property string pickingId: ""
  readonly property var picking: find(pickingId)
  // Everything the gallery offers. "source" draws the widget's contents.
  readonly property var types: [
    { type: "apps", name: "Apps", hint: "A grid of apps to launch", cols: 4, rows: 2,
      source: Qt.resolvedUrl("AppsWidget.qml") }
  ]

  function typeOf(type) { return types.find(entry => entry.type === type) ?? null; }
  function find(id) { return widgets.find(widget => widget.id === id) ?? null; }
  function on(outputName) { return widgets.filter(widget => widget.output === outputName); }

  function edit(outputName) { pickingId = ""; editingOutput = outputName; }
  function stopEditing() { editingOutput = ""; }

  function add(type, outputName, col, row) {
    const info = typeOf(type);
    if (!info) return;
    save(widgets.concat({ id: Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36),
      type: type, output: outputName, col: col, row: row, cols: info.cols, rows: info.rows, apps: [] }));
  }
  function change(id, values) {
    save(widgets.map(widget => widget.id === id ? Object.assign({}, widget, values) : widget));
  }
  function remove(id) {
    if (pickingId === id) pickingId = "";
    save(widgets.filter(widget => widget.id !== id));
  }
  function toggleApp(id, appId) {
    const apps = find(id)?.apps ?? [];
    change(id, { apps: apps.includes(appId) ? apps.filter(app => app !== appId) : apps.concat(appId) });
  }
  function save(next) {
    widgets = next;
    file.setText(JSON.stringify(next, null, 2) + "\n");
  }
  function valid(widget) {
    return widget && typeof widget.id === "string" && typeof widget.output === "string" && !!typeOf(widget.type)
        && [widget.col, widget.row].every(n => Number.isInteger(n) && n >= 0)
        && [widget.cols, widget.rows].every(n => Number.isInteger(n) && n > 0)
        && Array.isArray(widget.apps);
  }

  IpcHandler {
    target: "widgets"
    function edit(output: string): void { root.edit(output); }
    function close(): void { root.stopEditing(); }
  }

  FileView {
    id: file
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/pond-interface/widgets.json"
    printErrors: false
    blockLoading: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        const saved = JSON.parse(text());
        if (Array.isArray(saved) && JSON.stringify(saved) !== JSON.stringify(root.widgets))
          root.widgets = saved.filter(root.valid);
      } catch (e) { console.warn("Desktop widgets:", e); }
    }
  }
}
