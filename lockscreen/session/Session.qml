pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as Session
import "../frontend" as Frontend

Item {
    id: root

    required property var powerBackend
    property string displayName: ""
    property bool wifiConnected: false
    property bool hour24: false
    property list<string> presentationOutputs: []
    readonly property bool secure: lockSession.secure
    function holdsLock() { return lockSession.locked; }
    readonly property bool configuredOutputPresent: Quickshell.screens.some(screen => presentationOutputs.includes(screen.name))

    signal finished

    function showsPresentation(screen) {
        return !configuredOutputPresent || presentationOutputs.includes(screen.name);
    }

    Authentication {
        id: auth
        // Read fingers once the compositor confirms the lock, until an unlock starts.
        fingerprintWanted: lockSession.secure
            && (flow.phase === "editing" || flow.phase === "authenticating")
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
                displayName: root.displayName
                wifiConnected: root.wifiConnected
                hour24: root.hour24
            }
        }
    }
}
