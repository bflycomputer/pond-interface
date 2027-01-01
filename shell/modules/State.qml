pragma Singleton
import QtCore
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  readonly property var folders: [Quickshell.shellDir + "/modules/clocks",
    StandardPaths.writableLocation(StandardPaths.ConfigLocation).toString().replace("file://", "") + "/pond-interface/modules"]
  property var found: []
  property var installed: null
  property var chosen: null
  property var options: ({})
  property string editing: "time"
  readonly property var builtInTitles: ({media: "Music player", notifications: "Notifications"})
  readonly property var order: installed ? chosen ?? ["time", "minimap", "media", "notifications"] : []
  readonly property bool showsBattery: !installed || order.some(key => optionsFor(key).battery)

  function title(key) {
    return builtInTitles[key] ?? installed[key]?.title ?? key;
  }
  function summary(key) {
    const values = optionsFor(key);
    const count = (installed[key]?.options ?? []).filter(option => applies(option, values)).length;
    return count + (count === 1 ? " option" : " options");
  }
  function applies(option, values) {
    return Object.entries(option.when ?? {}).every(([name, wanted]) => [].concat(wanted).includes(values[name]));
  }
  function optionsFor(key) {
    const values = {};
    for (const {name, items, default: preset} of installed[key]?.options ?? []) {
      const value = options[key]?.[name];
      values[name] = typeof value === typeof preset && (items?.some(item => item.value === value) ?? true) ? value : preset;
    }
    return values;
  }
  function setOption(key, name, value) {
    options = Object.assign({}, options, {[key]: Object.assign({}, options[key], {[name]: value})});
    if (order.includes(key)) save();
  }
  function toggle(key) {
    chosen = order.includes(key) ? order.filter(other => other !== key) : order.concat(key);
    save();
  }
  function move(from, to) {
    const next = order.slice();
    next.splice(to, 0, ...next.splice(from, 1));
    chosen = next;
  }
  function save() {
    sidebarFile.setText(JSON.stringify({modules: order, options}, null, 2) + "\n");
  }
  function look() {
    // A list of a folder that doesn't exist shows the working directory instead.
    const lists = folderLists.instances.filter(list => String(list.folder) === list.wanted);
    if (folderLists.instances.length < folders.length || lists.some(list => list.status !== FolderListModel.Ready)) return;
    const next = [].concat(...lists.map(list => Array.from({length: list.count}, (_, index) => list.get(index, "filePath"))));
    if (installed) {
      if (String(next) !== String(found)) Quickshell.reload(false);
      return;
    }
    sidebarFile.waitForJob();
    found = next;
    installed = read();
  }
  function read() {
    const modules = {minimap: {title: "Minimap", description: "See where your windows are across workspaces."}};
    for (const {modelData: folder, manifest} of moduleFiles.instances) {
      if (!manifest.text()) continue;
      const key = folder.replace(/.*\//, "");
      try {
        const module = JSON.parse(manifest.text());
        if (!module.component) throw new Error("no component");
        modules[key] = Object.assign(module, {component: encodeURI(`file://${folder}/${module.component}`)});
      } catch (e) { console.warn(`${folder}/module.json:`, e); }
    }
    return modules;
  }

  FileView {
    id: sidebarFile
    path: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/pond-interface/sidebar.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        const {modules, options} = JSON.parse(text());
        root.chosen = modules?.filter((key, index) => modules.indexOf(key) === index);
        root.options = options ?? {};
      } catch (e) { console.warn("sidebar.json:", e); }
    }
    onLoadFailed: {
      root.chosen = null;
      root.options = {};
    }
  }
  Variants {
    id: folderLists
    model: root.folders
    FolderListModel {
      required property string modelData
      readonly property string wanted: encodeURI("file://" + modelData)
      folder: wanted
      showFiles: false
      onStatusChanged: root.look()
      onCountChanged: root.look()
    }
  }
  Variants {
    id: moduleFiles
    model: root.found
    FolderListModel {
      id: files
      required property string modelData
      readonly property FileView manifest: FileView {
        path: files.modelData + "/module.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: Quickshell.reload(false)
      }
      readonly property Instantiator watchers: Instantiator {
        model: files.count
        FileView {
          required property int index
          path: files.get(index, "filePath")
          preload: false
          watchChanges: true
          onFileChanged: Quickshell.reload(false)
        }
      }
      folder: encodeURI("file://" + modelData)
      nameFilters: ["*.qml", "*.js", "*.svg"]
      showDirs: false
    }
  }
}
