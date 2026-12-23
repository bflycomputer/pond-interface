pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// NetworkManager VPN profiles (WireGuard and VPN plugins such as OpenVPN).
// Quickshell.Networking does not expose them, so this reads nmcli and
// refreshes whenever `nmcli monitor` reports a change.
Singleton {
  id: root

  // {uuid, name, type, kind, active, state}
  property var connections: []
  readonly property bool anyActive: connections.some(c => c.active)
  property bool panelOpen: false
  // uuid -> "up" or "down" while nmcli works on it.
  property var pending: ({})
  property string errorText: ""

  onPanelOpenChanged: if (panelOpen) { errorText = ""; refresh(); }

  function refresh() {
    if (listQuery.running) refreshAgain = true;
    else listQuery.running = true;
  }
  property bool refreshAgain: false

  function isBusy(uuid) { return pending[uuid] !== undefined; }

  function setActive(connection, value) {
    if (isBusy(connection.uuid)) return;
    errorText = "";
    const next = Object.assign({}, pending);
    next[connection.uuid] = value ? "up" : "down";
    pending = next;
    actionComponent.createObject(root, {
      uuid: connection.uuid,
      name: connection.name,
      turningOn: value,
      command: ["/usr/bin/nmcli", "--wait", "30", "connection", value ? "up" : "down",
                "uuid", connection.uuid]
    });
  }

  // nmtui edits WireGuard profiles; plugin VPNs need nmcli's own editor.
  function openEditor(connection) {
    const command = connection && connection.type === "wireguard"
        ? ["nmtui", "edit", connection.uuid]
        : connection ? ["nmcli", "connection", "edit", "uuid", connection.uuid]
        : ["nmtui", "edit"];
    Quickshell.execDetached(["kitty", "--title",
        connection ? connection.name + " – VPN settings" : "Network connections"].concat(command));
  }

  // nmcli -t escapes ':' and '\' in values with a backslash.
  function splitTerse(line) {
    const fields = [];
    let current = "";
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      if (c === "\\" && i + 1 < line.length) current += line[++i];
      else if (c === ":") { fields.push(current); current = ""; }
      else current += c;
    }
    fields.push(current);
    return fields;
  }

  function kindName(type) {
    return type === "wireguard" ? "WireGuard" : "VPN";
  }

  Process {
    id: listQuery
    command: ["/usr/bin/nmcli", "-t", "-e", "yes", "-f", "NAME,UUID,TYPE,ACTIVE,STATE",
              "connection", "show"]
    environment: ({ "LC_ALL": "C" })
    stdout: StdioCollector {
      onStreamFinished: {
        root.connections = text.split("\n").filter(line => line !== "")
            .map(line => root.splitTerse(line))
            .filter(f => f[2] === "vpn" || f[2] === "wireguard")
            .map(([name, uuid, type, active, state]) => ({
              name, uuid, type, kind: root.kindName(type),
              active: active === "yes", state: state || ""
            }))
            .sort((a, b) => Number(b.active) - Number(a.active) || a.name.localeCompare(b.name));
      }
    }
    onExited: if (root.refreshAgain) { root.refreshAgain = false; running = true; }
  }

  // Any NetworkManager change can start or stop a VPN; batch the bursts.
  Process {
    id: monitor
    running: true
    command: ["/usr/bin/nmcli", "monitor"]
    environment: ({ "LC_ALL": "C" })
    stdout: SplitParser { onRead: monitorSettle.restart() }
    onExited: monitorRestart.start()
  }
  Timer { id: monitorSettle; interval: 250; onTriggered: root.refresh() }
  // NetworkManager restarted, or nmcli died: watch again shortly.
  Timer {
    id: monitorRestart
    interval: 5000
    onTriggered: { monitor.running = true; root.refresh(); }
  }

  Timer {
    interval: 3000
    repeat: true
    running: root.panelOpen
    onTriggered: root.refresh()
  }

  Component.onCompleted: refresh()

  Component {
    id: actionComponent
    Process {
      id: action
      required property string uuid
      required property string name
      required property bool turningOn
      running: true
      environment: ({ "LC_ALL": "C" })
      stderr: StdioCollector { id: errors }
      onExited: exitCode => {
        const next = Object.assign({}, root.pending);
        delete next[action.uuid];
        root.pending = next;
        if (exitCode !== 0) {
          const message = errors.text.trim();
          root.errorText = message.includes("Secrets were required") || message.includes("no secrets")
              ? "“" + action.name + "” needs a password. Save it in its settings."
              : message.includes("Timeout") ? "“" + action.name + "” timed out."
              : "Could not turn " + (action.turningOn ? "on" : "off") + " “" + action.name + "”.";
          console.warn("VPN:", message);
        }
        root.refresh();
        action.destroy();
      }
    }
  }
}
