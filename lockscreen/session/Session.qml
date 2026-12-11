pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Session
import "../frontend" as Frontend
import Pond.System

Item {
    id: root

    required property var powerBackend
    property string displayName: ""
    property bool wifiConnected: false
    property bool hour24: false
    property list<string> presentationOutputs: []
    property bool fingerprintUnlock: true
    readonly property bool secure: lockSession.secure
    function holdsLock() { return lockSession.locked; }
    readonly property bool configuredOutputPresent: Quickshell.screens.some(screen => presentationOutputs.includes(screen.name))

    signal finished

    function showsPresentation(screen) {
        return !configuredOutputPresent || presentationOutputs.includes(screen.name);
    }

    function fingerprintUnlocked() {
        // A finger is not input, so the displays the idle fade turned off
        // would stay dark through the unlock.
        Quickshell.execDetached(["niri", "msg", "action", "power-on-monitors"]);
        flow.fingerprintMatched();
    }

    Authentication { id: auth }
    Fingerprint {
        id: fingerprint
        active: root.fingerprintUnlock && lockSession.locked
        onMatched: root.fingerprintUnlocked()
    }
    Logind {
        id: logind
        // immurok's daemon unlocks through logind: when its sensor matches
        // while niri has the session's LockedHint set, it has logind unlock
        // the session, which is this signal. Nothing sets that request apart
        // from any other process of the user's asking logind the same, so the
        // signal is a match only where such an agent is installed.
        onUnlockRequested: if (logind.unlockAgent && root.fingerprintUnlock) root.fingerprintUnlocked()
    }
    Session.Transition {
        id: handoff
        controller: ui.controller
        exitTransition: ui.exitTransition
        released: flow.phase === "exiting"
        displayName: root.displayName
        wifiConnected: root.wifiConnected
        hour24: root.hour24
        presentationOutputs: Quickshell.screens.filter(screen => root.showsPresentation(screen)).map(screen => screen.name)
    }
    Frontend.Controller {
        id: ui
        powerBackend: root.powerBackend
        inputBlocked: !auth.pamReady
    }
    SessionController {
        id: flow
        frontend: ui
        authentication: auth
        transition: handoff
        onReleaseRequested: lockSession.locked = false
        onFinished: root.finished()
    }

    WlSessionLock {
        id: lockSession
        locked: true

        WlSessionLockSurface {
            id: surface
            readonly property bool showPresentation: root.showsPresentation(screen)
            color: showPresentation ? "#1a1409" : "black"

            Frontend.Screen {
                anchors.fill: parent
                controller: ui
                showPresentation: surface.showPresentation
                fingerprintStatus: fingerprint.active && fingerprint.available ? fingerprint.status
                    : logind.unlockAgent && root.fingerprintUnlock && lockSession.locked ? "ready" : ""
                displayName: root.displayName
                wifiConnected: root.wifiConnected
                hour24: root.hour24
            }
        }
    }
}
