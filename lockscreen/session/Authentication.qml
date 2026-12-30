import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Pond.System

AuthSession {
    id: root

    property bool probePamService: true
    property string pamConfig: Quickshell.env("POND_PAM_SERVICE") || "login"
    readonly property int maxFingerprintFailures: 3
    readonly property bool fingerprintAvailable: fingerprint.available

    signal fingerprintMatched

    readonly property string pamConfigDirectory: "/etc/pam.d"
    backend: nativePam
    successResult: PamResult.Success
    failedResult: PamResult.Failed
    maxTriesResult: PamResult.MaxTries
    onSucceeded: {
        fingerprintRetry.stop();
        fingerprint.abort();
    }

    Component.onCompleted: {
        if (!probePamService)
            return;
        if (Quickshell.env("POND_PAM_SERVICE")) {
            pamReady = true;
        } else {
            detectPamServiceProc.running = true;
        }
    }

    Process {
        id: detectPamServiceProc
        command: ["sh", "-c", "if [ -f /etc/pam.d/login ]; then printf '%s\\n' login; elif [ -f /etc/pam.d/system-auth ]; then printf '%s\\n' system-auth; elif [ -f /etc/pam.d/common-auth ]; then printf '%s\\n' common-auth; else exit 1; fi"]

        stdout: StdioCollector {
            onStreamFinished: {
                const service = String(text || "").trim();
                if (service.length > 0) {
                    root.pamConfig = service;
                    root.pamReady = true;
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.authenticationError("No supported PAM service is available");
        }
    }

    PamContext {
        id: nativePam
        configDirectory: root.pamConfigDirectory
        config: root.pamConfig
        // An empty user makes PamContext resolve getuid() itself. Avoid trusting
        // a mutable environment variable for the authentication identity.
        user: ""
    }

    FileView {
        id: enrolled
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/pond-interface/fingerprint-enrolled"
        blockLoading: true
        printErrors: false
    }

    PamContext {
        id: fingerprint
        property int failures: 0
        property bool available: enrolled.text() === "true"
        configDirectory: "pam.d"
        config: "fingerprint"
        user: ""
        onPamMessage: if (!messageIsError) available = true
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.fingerprintMatched();
            } else if (result !== PamResult.MaxTries) {
                available = false;
                fingerprintRetry.start();
            } else if (++failures < root.maxFingerprintFailures) {
                start();
            } else {
                available = false;
            }
        }
    }

    Process {
        id: enrollmentCheck
        property bool answered: false
        // Suspend deactivates the session, and fprintd then refuses the call: exit 2, not "none enrolled".
        command: ["sh", "-c", "case $(fprintd-list \"$(id -un)\" 2>&1) in *' - #'*) exit 0;; *'failed:'*|*'Impossible to get devices:'*) exit 2;; *) exit 1;; esac"]
        running: true
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 2) {
                fingerprintRetry.start();
                return;
            }
            answered = true;
            fingerprint.available = exitCode === 0;
            enrolled.setText(String(fingerprint.available));
            if (fingerprint.available)
                fingerprint.start();
        }
    }

    Timer {
        id: fingerprintRetry
        interval: 1000
        onTriggered: {
            interval = Math.min(interval * 2, 60000);
            if (enrollmentCheck.answered)
                fingerprint.start();
            else
                enrollmentCheck.running = true;
        }
    }

    Timer {
        interval: 5000
        running: fingerprint.active
        onTriggered: fingerprintRetry.interval = 1000
    }

    Logind {
        onPreparingForSleepChanged: {
            if (!preparingForSleep && fingerprintRetry.running) {
                fingerprintRetry.interval = 1000;
                fingerprintRetry.restart();
            }
        }
    }
}
