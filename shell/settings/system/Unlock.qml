pragma Singleton
import QtQuick
import QtCore
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  property bool fingerprint: true

  function setFingerprint(enabled) {
    fingerprint = enabled;
    file.setText(JSON.stringify({fingerprint: fingerprint}) + "\n");
  }

  FileView {
    id: file
    path: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/pond-interface/fingerprint.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try { root.fingerprint = JSON.parse(text()).fingerprint !== false; }
      catch (e) { console.warn("Fingerprint unlock:", e); }
    }
  }
}
