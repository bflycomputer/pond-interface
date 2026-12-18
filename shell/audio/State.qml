pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

// Shared PipeWire authority for the sidebar sound controls. The UI consumes
// real device nodes directly, so device names, selection and volume stay in
// sync with keyboard shortcuts and every other PipeWire client.
Singleton {
  id: root

  readonly property var sink: Pipewire.ready
      ? Pipewire.defaultAudioSink : null
  readonly property var source: Pipewire.ready ? Pipewire.defaultAudioSource : null
  readonly property var deviceNodes: Pipewire.ready ? Pipewire.nodes.values.filter(node =>
      !node.isStream && node.name !== "quickshell" && node.properties["media.name"] !== "quickshell") : []
  readonly property var outputDevices: deviceNodes.filter(node =>
      node.isSink && !unpluggedDevices[node.name])
  readonly property var inputDevices: deviceNodes.filter(node =>
      !node.isSink && node.audio && !unpluggedDevices[node.name])

  readonly property real outputVolume: clampVolume(
      sink && sink.audio ? sink.audio.volume : 0)
  readonly property real inputVolume: clampVolume(
      source && source.audio ? source.audio.volume : 0)
  readonly property bool hasOutput: !!(sink && sink.audio)
  readonly property bool hasInput: !!(source && source.audio)
  readonly property bool outputMuted: hasOutput && sink.audio.muted
  readonly property bool inputMuted: hasInput && source.audio.muted

  readonly property var streams: Pipewire.ready ? Pipewire.nodes.values.filter(node =>
      node.isStream && node.isSink && node.audio) : []
  readonly property var apps: {
    const groups = new Map();
    for (const node of [...streams].sort((a, b) => b.id - a.id)) {
      const name = node.properties["application.name"] || node.name;
      if (!groups.has(name))
        groups.set(name, { name: name, nodes: [] });
      groups.get(name).nodes.push(node);
    }
    const apps = Array.from(groups.values());
    for (const app of apps)
      app.icon = appIcon(app.nodes);
    return apps;
  }

  property var unpluggedDevices: ({})
  property int observedSinkId: -1
  property double suppressExternalUntil: 0

  signal keyboardOutputVolumeChanged(real value)
  signal keyboardInputMuteChanged()

  function clampVolume(value) {
    const numeric = Number(value);
    if (!isFinite(numeric))
      return 0;
    return Math.max(0, Math.min(1, numeric));
  }

  function displayName(node) {
    if (!node)
      return "Unknown device";
    return String(node.description || node.nickname || node.name
                  || "Unknown device");
  }

  function suppressExternalChanges(duration) {
    suppressExternalUntil = Math.max(
        suppressExternalUntil, Date.now() + (duration || 300));
  }

  function setOutputVolume(value) {
    if (!hasOutput)
      return;
    suppressExternalChanges(350);
    sink.audio.muted = false;
    sink.audio.volume = clampVolume(value);
  }

  function setInputVolume(value) {
    if (!hasInput)
      return;
    source.audio.muted = false;
    source.audio.volume = clampVolume(value);
  }

  function adjustOutputVolume(delta) {
    if (!hasOutput) return;
    setOutputVolume(outputVolume + delta);
    keyboardOutputVolumeChanged(outputVolume);
  }

  function toggleOutputMute() {
    if (!hasOutput) return;
    sink.audio.muted = !sink.audio.muted;
  }

  function toggleInputMute() {
    if (hasInput) source.audio.muted = !source.audio.muted;
  }

  function appIcon(nodes) {
    const names = [];
    for (const node of nodes)
      names.push(node.properties["application.icon-name"],
                 node.properties["application.process.binary"],
                 node.properties["application.name"], node.name);
    const known = names.filter(name => name);
    const entry = known.map(name => DesktopEntries.heuristicLookup(name)).find(entry => entry)
        || DesktopEntries.applications.values.find(entry => known.includes(entry.name));
    return NiriMsg._appInfo(entry ? entry.id : known[0] || "").iconSource;
  }

  function setAppVolume(app, value) {
    for (const node of app.nodes) {
      node.audio.muted = false;
      node.audio.volume = Math.max(0, Math.min(2, value));
    }
  }

  function setOutputDevice(node) {
    if (!node || !Pipewire.ready)
      return;
    suppressExternalChanges(500);
    Pipewire.preferredDefaultAudioSink = node;
  }

  function setInputDevice(node) {
    if (!node || !Pipewire.ready)
      return;
    Pipewire.preferredDefaultAudioSource = node;
  }

  function refreshPorts() {
    portQuery.running = true;
  }

  function receivePorts(text) {
    const server = JSON.parse(text);
    const unplugged = {};
    for (const device of server.sinks.concat(server.sources)) {
      if (device.ports.length > 0 && device.ports.every(
          port => port.availability === "not available"))
        unplugged[device.name] = true;
    }
    unpluggedDevices = unplugged;
  }

  onOutputMutedChanged: keyboardOutputVolumeChanged(outputVolume)
  onInputMutedChanged: if (hasInput) keyboardInputMuteChanged()

  onOutputVolumeChanged: {
    const currentSinkId = sink ? Number(sink.id) : -1;
    if (currentSinkId !== observedSinkId) {
      observedSinkId = currentSinkId;
      return;
    }
    if (Date.now() >= suppressExternalUntil)
      keyboardOutputVolumeChanged(outputVolume);
  }

  Connections {
    target: Pipewire
    function onDefaultAudioSinkChanged() {
      root.suppressExternalChanges(500);
      root.observedSinkId = root.sink ? Number(root.sink.id) : -1;
    }
  }

  PwObjectTracker { objects: [root.sink, root.source].filter(node => node !== null).concat(root.streams) }

  Process {
    id: portQuery
    command: ["pactl", "-f", "json", "list"]
    environment: ({ "LC_ALL": "C" })
    running: true
    stdout: StdioCollector { onStreamFinished: root.receivePorts(text) }
  }
}
