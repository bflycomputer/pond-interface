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

    Authentication { id: auth }
    Fingerprint {
        id: fingerprint
        active: root.fingerprintUnlock && lockSession.locked
        onMatched: {
            // A finger is not input, so the displays the idle fade turned off
            // would stay dark through the unlock.
            Quickshell.execDetached(["niri", "msg", "action", "power-on-monitors"]);
            flow.fingerprintMatched();
        }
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
                fingerprintStatus: fingerprint.active && fingerprint.available ? fingerprint.status : ""
                displayName: root.displayName
                wifiConnected: root.wifiConnected
                hour24: root.hour24
            }
        }
    }
}
