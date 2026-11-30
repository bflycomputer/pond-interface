pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".." as Settings
import "../.." as Shell

Settings.Modal {
  id: root
  objectName: "passwordPanel"
  title: "Change password"; closeLabel: "Back to System"; bodyTop: 72
  implicitWidth: 390
  contentHeight: 373
  readonly property color errorColor: "#FA6D80"
  readonly property bool mismatch: !next.text.startsWith(again.text)
  readonly property bool ready: !!current.text && !!next.text && next.text === again.text && !passwd.running
  property Item failed: null
  property string failedText
  readonly property Item errorField: mismatch ? again : failed
  onBackRequested: Settings.State.back()
  Keys.onEscapePressed: Settings.State.back()

  function submit() {
    if (!ready) return;
    passwd.stdinEnabled = true;
    passwd.running = true;
  }

  Process {
    id: passwd
    command: ["passwd"]
    environment: ({LC_ALL: "C"})
    stderr: StdioCollector { id: output }
    onStarted: {
      write([current.text, next.text, again.text, ""].join("\n"));
      stdinEnabled = false;
    }
    onExited: exitCode => {
      if (exitCode === 0) {
        Settings.State.toast("Password changed");
        Settings.State.back();
        return;
      }
      const rejected = output.text.split("Retype new password: ")[1];
      root.failedText = rejected ? rejected.split("\n")[0] : "Incorrect password";
      root.failed = rejected ? next : current;
    }
  }

  Repeater {
    model: ["Current password", "New password", "Confirm new password"]
    delegate: Text {
      required property string modelData
      required property int index
      x: 30; anchors.baseline: parent.top; anchors.baselineOffset: 19 + index * 95
      text: modelData; color: Shell.Theme.colors.text
      font.family: Shell.Theme.fontFamily; font.weight: Font.Medium; font.pixelSize: 13
    }
  }
  Shell.Field {
    id: current
    objectName: "passwordCurrent"
    x: 30; y: 31; width: 330; password: true
    placeholderText: "Enter current password"
    border.color: root.errorColor; border.width: root.errorField === current ? 1 : 0
    onTextChanged: root.failed = null
    onAccepted: root.submit()
  }
  Shell.Field {
    id: next
    objectName: "passwordNew"
    x: 30; y: 126; width: 330; password: true
    placeholderText: "Enter new password"
    border.color: root.errorColor; border.width: root.errorField === next ? 1 : 0
    onTextChanged: root.failed = null
    onAccepted: root.submit()
  }
  Shell.Field {
    id: again
    objectName: "passwordConfirmation"
    x: 30; y: 221; width: 330; password: true
    placeholderText: "Enter new password"
    border.color: root.errorColor; border.width: root.errorField === again ? 1 : 0
    onTextChanged: root.failed = null
    onAccepted: root.submit()
  }
  Text {
    objectName: "passwordError"
    visible: !!root.errorField
    x: 30; anchors.baseline: parent.top; anchors.baselineOffset: (root.errorField?.y ?? 0) + 58
    text: root.mismatch ? "Passwords don’t match" : root.failedText
    color: root.errorColor
    font.family: Shell.Theme.fontFamily; font.weight: Font.Medium
    font.pixelSize: 11; font.letterSpacing: 0.11
  }
  Rectangle {
    objectName: "passwordConfirm"
    x: 30; y: 295; width: 330; height: 48; radius: 24
    color: Shell.PanelStyle.accent; opacity: root.ready ? 1 : 0.3
    layer.enabled: !root.ready
    Accessible.role: Accessible.Button
    Accessible.name: "Confirm"
    Accessible.onPressAction: root.submit()
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.baseline: parent.top; anchors.baselineOffset: 30
      text: "Confirm"; color: Shell.PanelStyle.accentText
      font.family: Shell.Theme.fontFamily; font.weight: Font.Medium; font.pixelSize: 15
    }
    HoverHandler { enabled: root.ready; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: root.submit() }
  }
}
