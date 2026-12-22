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
    readonly property bool fingerprintAvailable: fingerprint.scanning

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

    PamContext {
        id: fingerprint
        property int failures: 0
        property bool scanning: false
        configDirectory: "pam.d"
        config: "fingerprint"
        user: ""
        onPamMessage: if (!messageIsError) scanning = true
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.fingerprintMatched();
            } else if (result !== PamResult.MaxTries) {
                scanning = false;
                fingerprintRetry.start();
            } else if (++failures < root.maxFingerprintFailures) {
                start();
            } else {
                scanning = false;
            }
        }
    }

    Process {
        command: ["sh", "-c", "fprintd-list \"$(id -un)\" 2>/dev/null | grep -q '^ - #'"]
        running: true
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                fingerprint.scanning = true;
                fingerprint.start();
            }
        }
    }

    Timer {
        id: fingerprintRetry
        interval: 1000
        onTriggered: {
            interval = Math.min(interval * 2, 60000);
            fingerprint.start();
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
