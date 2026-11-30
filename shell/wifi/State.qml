pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Network objects update through NetworkManager signals. Commands remain for
// operations requiring completion/error replies and details absent from the API.
Singleton {
  id: root

  readonly property bool enabled: Networking.wifiEnabled
  readonly property var adapters: Networking.devices.values.filter(d => d.type === DeviceType.Wifi)
  readonly property var adapter: adapters.find(d => d.connected) || adapters[0] || null
  readonly property var connectedWiredAdapters: Networking.devices.values.filter(
      d => d.type === DeviceType.Wired && d.connected)
  readonly property bool wiredConnected: connectedWiredAdapters.length > 0
  readonly property var wiredNetworks: connectedWiredAdapters.map(d => ({
      name: d.network?.name || "Ethernet", device: d.name, wired: true, connected: true
  }))
  readonly property bool wifiConnected: enabled && Networking.wifiHardwareEnabled
      && !!adapter && adapter.connected
  // Unknown connectivity does not mean no internet.
  readonly property bool internetUnavailable: Networking.connectivity === NetworkConnectivity.None
      || Networking.connectivity === NetworkConnectivity.Portal
      || Networking.connectivity === NetworkConnectivity.Limited
  readonly property bool captivePortal: Networking.connectivity === NetworkConnectivity.Portal
  readonly property string statusIcon: wiredConnected
      ? (internetUnavailable ? "wifi/ethernet-no-internet.svg" : "wifi/ethernet.svg")
      : !wifiConnected ? "wifi/disconnected.svg"
      : internetUnavailable ? "wifi/no-internet.svg" : "wifi.svg"
  readonly property string device: adapter ? adapter.name : ""
  readonly property string rateDevice: wiredConnected ? connectedWiredAdapters[0].name : device
  readonly property string connectedSsid: networks.find(n => n.connected)?.ssid || ""
  readonly property var networks: (adapter ? adapter.networks.values : [])
      .filter(n => n.connected || n.signalStrength > 0)
      .map(n => ({ssid: n.name, signal: n.signalStrength * 100,
                 bars: n.signalStrength >= 0.6 ? 3 : n.signalStrength >= 0.35 ? 2 : 1,
                 locked: n.security !== WifiSecurityType.Open
                     && n.security !== WifiSecurityType.Owe, connected: n.connected,
                 enterprise: n.security === WifiSecurityType.WpaEap
                     || n.security === WifiSecurityType.Wpa2Eap,
                 known: n.known, uuids: n.nmSettings.filter(s => s).map(s => s.uuid)}))
      .sort((a, b) => Number(b.connected) - Number(a.connected)
          || b.signal - a.signal || a.ssid.localeCompare(b.ssid))
  readonly property string uploadRate: txCounter.rate
  readonly property string downloadRate: rxCounter.rate
  property string phase: "idle"
  property string statusText: ""
  property string pendingSsid: ""
  property bool panelOpen: false
  property var rateConsumers: []
  readonly property bool ratesRequested: panelOpen || rateConsumers.length > 0
  readonly property bool samplingRates: ratesRequested && rateDevice !== ""
  property string linkSpeed: "—"
  property string band: "—"
  property string ipv4: "—"
  property string gateway: "—"
  property string dns: "—"

  property string _actionKind: ""
  property string _actionError: ""
  property string _connectionUuid: ""
  property bool _passwordFailed: false
  property var _actionQueue: []
  property bool _actionSequenceActive: false

  signal actionFinished(string kind, bool success, string message)

  Binding {
    target: root.adapter
    property: "scannerEnabled"
    value: root.panelOpen
    when: root.adapter !== null
    restoreMode: Binding.RestoreBindingOrValue
  }

  onPanelOpenChanged: refreshDetails()
  onConnectedSsidChanged: {
    linkSpeed = band = ipv4 = gateway = dns = "—";
    refreshDetails();
  }
  onCaptivePortalChanged: if (captivePortal) openPortalLoginIfWatching()

  function setRateConsumer(consumer, active) {
    const next = rateConsumers.filter(item => item !== consumer);
    if (active)
      next.push(consumer);
    rateConsumers = next;
  }

  onDeviceChanged: {
    linkSpeed = band = "—";
    ipv4 = gateway = dns = "—";
    refreshDetails();
  }

  function formatRate(bytesPerSecond) {
    const value = Math.max(0, Number(bytesPerSecond) || 0) * 8;
    if (value >= 1e9)
      return (value / 1e9).toFixed(value >= 1e10 ? 0 : 1) + "Gb";
    if (value >= 1e6)
      return (value / 1e6).toFixed(value >= 1e7 ? 0 : 1) + "Mb";
    if (value >= 1e3)
      return (value / 1e3).toFixed(value >= 1e4 ? 0 : 1) + "Kb";
    return Math.round(value) + "b";
  }

  function setWifiEnabled(value) {
    runAction("toggle", ["/usr/bin/nmcli", "radio", "wifi",
                         value ? "on" : "off"], "");
  }

  function createUuid() {
    return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
      const random = Math.floor(Math.random() * 16);
      const value = c === "x" ? random : (random & 0x3) | 0x8;
      return value.toString(16);
    });
  }

  function connectNetwork(ssid, password, hidden, securityMode, enterprise) {
    const target = String(ssid || "");
    if (target === "")
      return;

    const mode = String(securityMode || "auto");
    if (mode !== "auto") {
      const uuid = createUuid();
      const addCommand = [
        "/usr/bin/nmcli", "connection", "add", "type", "wifi",
        "con-name", target, "connection.uuid", uuid,
        "802-11-wireless.ssid", target,
        "802-11-wireless.hidden", hidden ? "yes" : "no"
      ];
      if (device !== "")
        addCommand.push("ifname", device);

      const secret = String(password || "");
      switch (mode) {
      case "open":
        // An open connection has no wireless-security setting ("none" is WEP).
        break;
      case "owe":
        addCommand.push("802-11-wireless-security.key-mgmt", "owe");
        break;
      case "wpa":
        addCommand.push("802-11-wireless-security.key-mgmt", "wpa-psk",
                        "802-11-wireless-security.proto", "wpa",
                        "802-11-wireless-security.psk", secret);
        break;
      case "wpa2":
        addCommand.push("802-11-wireless-security.key-mgmt", "wpa-psk",
                        "802-11-wireless-security.proto", "rsn",
                        "802-11-wireless-security.psk", secret);
        break;
      case "sae":
        addCommand.push("802-11-wireless-security.key-mgmt", "sae",
                        "802-11-wireless-security.psk", secret);
        break;
      case "wep":
        addCommand.push("802-11-wireless-security.key-mgmt", "none",
                        "802-11-wireless-security.wep-key0", secret,
                        "802-11-wireless-security.wep-key-type", "key");
        break;
      case "wpa-eap": {
        const caCertificate = enterprise.caCertificate;
        addCommand.push("802-11-wireless-security.key-mgmt", "wpa-eap",
                        "802-1x.eap", enterprise.eap,
                        "802-1x.phase2-auth", enterprise.phase2,
                        "802-1x.identity", enterprise.identity,
                        "802-1x.password", secret,
                        "802-1x.domain-suffix-match", enterprise.domain,
                        "802-1x.system-ca-certs", caCertificate ? "no" : "yes");
        if (enterprise.anonymousIdentity)
          addCommand.push("802-1x.anonymous-identity", enterprise.anonymousIdentity);
        if (caCertificate)
          addCommand.push("802-1x.ca-cert", caCertificate);
        break;
      }
      default:
        addCommand.push("802-11-wireless-security.key-mgmt", "wpa-psk",
                        "802-11-wireless-security.psk", secret);
        break;
      }

      runActionSequence("connect", [
        addCommand,
        ["/usr/bin/nmcli", "connection", "up", "uuid", uuid]
      ], target, uuid);
      return;
    }

    const savedNetwork = networks.find(n => n.ssid === target && n.known);
    if (!password && savedNetwork && savedNetwork.uuids.length > 0) {
      const uuid = savedNetwork.uuids[0];
      runActionSequence("connect", [
        ["/usr/bin/nmcli", "connection", "up", "uuid", uuid]
      ], target, uuid);
      return;
    }

    const command = ["/usr/bin/nmcli", "device", "wifi", "connect", target];
    if (String(password || "") !== "")
      command.push("password", String(password));
    if (hidden)
      command.push("hidden", "yes");
    if (device !== "")
      command.push("ifname", device);
    runAction("connect", command, target);
  }

  function disconnect() {
    if (device === "")
      return;
    runAction("disconnect",
              ["/usr/bin/nmcli", "device", "disconnect", device],
              connectedSsid);
  }

  function forget(network) {
    runActionSequence("forget", network.uuids.map(uuid =>
        ["/usr/bin/nmcli", "connection", "delete", "uuid", uuid]), network.ssid);
  }

  function openPortalLogin() {
    portalProbe.running = true;
  }

  function watchForPortal() {
    portalWatch.restart();
    portalSettle.restart();
    if (Networking.canCheckConnectivity)
      Networking.checkConnectivity();
  }

  function openPortalLoginIfWatching() {
    if (!portalWatch.running)
      return;
    portalWatch.stop();
    portalSettle.stop();
    openPortalLogin();
  }

  function runAction(kind, command, ssid) {
    runActionSequence(kind, [command], ssid);
  }

  function runActionSequence(kind, commands, ssid, connectionUuid) {
    if (actionProcess.running || _actionSequenceActive
        || !commands || commands.length === 0)
      return;
    portalWatch.stop();
    portalSettle.stop();
    _actionKind = kind;
    _actionError = "";
    _connectionUuid = String(connectionUuid || "");
    _passwordFailed = false;
    _actionQueue = commands.slice(1);
    _actionSequenceActive = true;
    pendingSsid = ssid;
    phase = kind === "connect" ? "connecting" : "working";
    statusText = kind === "connect"
        ? "Connecting to “" + ssid + "”…" : "Applying Wi-Fi change…";
    actionProcess.command = commands[0];
    actionProcess.running = true;
  }

  function refreshDetails() {
    if (!panelOpen || device === "")
      return;
    detailQuery.running = true;
    linkQuery.running = true;
  }

  component Counter: FileView {
    required property string counterName
    property real previous: -1
    property double previousTime: 0
    property string rate: "0b"
    path: root.samplingRates
        ? "/sys/class/net/" + root.rateDevice + "/statistics/" + counterName : ""
    printErrors: false
    onPathChanged: { previous = -1; previousTime = 0; rate = "0b"; }
    onLoaded: {
      const bytes = Number(text().trim());
      if (!root.samplingRates || !Number.isFinite(bytes)) return;
      const now = Date.now();
      if (previous >= 0)
        rate = root.formatRate((bytes - previous) / Math.max(0.05, (now - previousTime) / 1000));
      previous = bytes;
      previousTime = now;
    }
  }
  Counter { id: txCounter; counterName: "tx_bytes" }
  Counter { id: rxCounter; counterName: "rx_bytes" }

  Process {
    id: detailQuery
    command: root.device === "" ? []
        : ["/usr/bin/nmcli", "--escape", "no", "-g",
           "IP4.ADDRESS,IP4.GATEWAY,IP4.DNS", "device", "show", root.device]
    environment: ({ "LC_ALL": "C" })
    stdout: StdioCollector {
      onStreamFinished: {
        const [address = "", gateway = "", dns = ""] = text.split("\n");
        root.ipv4 = address.split(" | ")[0].split("/")[0] || "—";
        root.gateway = gateway || "—";
        root.dns = dns.split(" | ")[0] || "—";
      }
    }
  }

  Process {
    id: linkQuery
    command: root.device === "" ? []
        : ["/usr/bin/iw", "dev", root.device, "link"]
    environment: ({ "LC_ALL": "C" })
    stdout: StdioCollector {
      onStreamFinished: {
        let linkSpeed = "—";
        let width = "—";
        let frequency = 0;
        for (const line of text.split("\n")) {
          const trimmed = line.trim();
          if (trimmed.startsWith("freq:")) frequency = Number(trimmed.slice(5));
          if (trimmed.indexOf("rx bitrate:") === 0) {
            const value = trimmed.slice(11).trim();
            const speed = value.match(/^([0-9.]+)\s+MBit\/s/i);
            const channelWidth = value.match(/([0-9]+)MHz/i);
            if (speed)
              linkSpeed = speed[1] + " Mbps";
            if (channelWidth)
              width = channelWidth[1] + " MHz";
          }
        }
        root.linkSpeed = linkSpeed;
        const band = frequency >= 5925 ? "6 GHz" : frequency >= 4900 ? "5 GHz"
            : frequency >= 2400 ? "2.4 GHz" : "—";
        const channel = frequency === 2484 ? 14 : frequency === 5935 ? 2
            : frequency >= 5950 ? (frequency - 5950) / 5
            : frequency >= 5000 ? (frequency - 5000) / 5
            : frequency >= 4910 ? (frequency - 4000) / 5
            : frequency >= 2400 ? (frequency - 2407) / 5 : "—";
        root.band = band + " / " + channel + " / " + width;
      }
    }
  }

  Process {
    id: actionProcess
    environment: ({ "LC_ALL": "C" })
    stderr: StdioCollector {
      onStreamFinished: root._actionError = text.trim()
    }
    onExited: exitCode => {
      const success = exitCode === 0;
      if (!success && !root._passwordFailed && root._actionKind === "connect"
          && (root._actionError.includes("Secrets were required")
              || root._actionError.includes("no secrets provided"))) {
        root._passwordFailed = true;
        const network = root.adapter && root.adapter.networks.values
            .find(n => n.name === root.pendingSsid);
        const uuid = root._connectionUuid || (network?.nmSettings[0]?.uuid) || "";
        root._connectionUuid = uuid;
        root._actionQueue = uuid
            ? [["/usr/bin/nmcli", "connection", "delete", "uuid", uuid]] : [];
      }
      if ((success || root._passwordFailed) && root._actionQueue.length > 0) {
        const nextCommand = root._actionQueue.shift();
        root._actionError = "";
        Qt.callLater(function() {
          actionProcess.command = nextCommand;
          actionProcess.running = true;
        });
        return;
      }
      root._actionQueue = [];
      root._actionSequenceActive = false;
      const succeeded = success && !root._passwordFailed;
      if (root._passwordFailed && !success && root._connectionUuid !== "")
        console.warn("Failed Wi-Fi profile cleanup:", root._actionError);
      root.phase = succeeded ? "complete" : "failed";
      if (succeeded) {
        root.statusText = root._actionKind === "connect"
            ? "Connected to “" + root.pendingSsid + "”" : "Wi-Fi updated";
      } else if (root._actionKind === "connect") {
        if (root._passwordFailed)
          root.statusText = "Incorrect password";
        else if (root._actionError.includes("No network with SSID"))
          root.statusText = "Network not found";
        else if (root._actionError.includes("802-1x.ca-cert"))
          root.statusText = "Unable to read CA certificate";
        else if (root._actionError.includes("Timeout"))
          root.statusText = "Connection timeout";
        else
          root.statusText = "Connection failed";
      } else {
        root.statusText = root._actionError || "Unable to update Wi-Fi";
      }
      root.actionFinished(root._actionKind, succeeded, root.statusText);
      if (succeeded && root._actionKind === "connect")
        root.watchForPortal();
      root.refreshDetails();
    }
  }

  Timer {
    interval: 5000
    repeat: true
    running: root.panelOpen
    onTriggered: root.refreshDetails()
  }

  // Browsers force ping.archlinux.org to HTTPS (HSTS preload), which turns the
  // portal's interception into a certificate error. curl keeps no HSTS state, so
  // it receives the portal's redirect and the browser opens the login page itself.
  Process {
    id: portalProbe
    command: ["/usr/bin/curl", "-sS", "-o", "/dev/null", "--max-time", "5",
              "-w", "%{redirect_url}", "http://ping.archlinux.org/nm-check.txt"]
    stdout: StdioCollector {
      onStreamFinished: {
        const loginUrl = text.trim();
        // Portals that answer without a redirect still intercept plain HTTP.
        Qt.openUrlExternally(/^https?:\/\//i.test(loginUrl)
            ? loginUrl : "http://neverssl.com/");
      }
    }
  }

  // NetworkManager reports a portal shortly after activation; only a connect
  // made from the panel opens the login page.
  Timer { id: portalWatch; interval: 30000 }
  // A portal state that carries over from the previous network emits no change.
  Timer {
    id: portalSettle
    interval: 3000
    onTriggered: if (root.captivePortal) root.openPortalLoginIfWatching()
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.samplingRates
    onTriggered: { txCounter.reload(); rxCounter.reload(); }
  }
}
