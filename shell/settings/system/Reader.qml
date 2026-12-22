pragma Singleton
import QtQuick
import ".." as Settings
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  readonly property list<string> slots: [
    "right-index-finger", "left-index-finger", "right-thumb", "left-thumb", "right-middle-finger",
    "left-middle-finger", "right-ring-finger", "left-ring-finger", "right-little-finger", "left-little-finger"
  ]
  property var enrolled: null
  readonly property bool present: enrolled !== null
  readonly property var fingers: slots.map((id, index) => ({id, name: "Finger " + (index + 1)}))
      .filter(finger => present && enrolled.includes(finger.id))
  readonly property bool full: fingers.length >= 5
  property bool prompting: false
  readonly property bool authorizing: prompting || removal.running
  property int stages: 1
  property int passed: 0
  property bool scanning: false
  property string result: ""
  property bool done: false
  readonly property bool enrolling: Settings.State.opened && Settings.State.page === "enroll"
  onEnrollingChanged: if (!enrolling) send("stop")

  function send(command) { if (helper.running) helper.write(command + "\n"); }
  function enroll() { if (!full) send("enroll " + slots.find(id => !enrolled.includes(id))); }
  function remove(finger) {
    if (removal.running) return;
    removal.command = ["python3", Quickshell.shellDir + "/settings/system/reader.py", finger];
    removal.running = true;
  }
  function receive(message) {
    if (message.fingers !== undefined) enrolled = message.fingers;
    if (message.prompting !== undefined) prompting = message.prompting;
    if (message.stages) stages = message.stages;
    if (message.started) {
      passed = 0; scanning = false; result = ""; done = false;
      if (!enrolling) Settings.State.openPage("enroll");
    }
    if (message.touching) { scanning = true; result = ""; }
    if (message.result) {
      scanning = false; result = message.result; done = message.done;
      if (result === "enroll-stage-passed") passed++;
    }
  }

  Process {
    id: helper
    command: ["python3", Quickshell.shellDir + "/settings/system/reader.py"]
    running: Settings.State.opened
    stdinEnabled: true
    stdout: SplitParser { onRead: line => root.receive(JSON.parse(line)) }
    onExited: root.prompting = false
  }
  Process {
    id: removal
    onExited: root.send("list")
  }
}
