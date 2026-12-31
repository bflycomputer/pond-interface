import QtQuick
import QtQuick.VectorImage

Item {
    id: root

    required property var theme
    required property var visual

    width: 80
    height: 80
    opacity: visual.mode === "hidden" ? 0 : 1

    function isShapeMode() {
        return visual.mode === "shape" || visual.mode === "delete";
    }

    function shapeSource(shape) {
        const index = Math.max(0, Math.min(3, shape));
        const names = ["flower", "hexagon", "lily", "leaf"];
        const prefix = visual.mode === "delete" && index > 0 ? "glyph" : "shape";
        return Qt.resolvedUrl("../assets/" + prefix + "-" + names[index] + ".svg");
    }

    Rectangle {
        anchors.fill: parent
        color: {
            if (root.visual.mode === "caretOn" || root.visual.mode === "caretEnter")
                return root.theme.orange;
            if (root.visual.mode === "shape")
                return root.theme.lavender;
            if (root.visual.mode === "delete" || root.visual.mode === "errorFill")
                return root.theme.error;
            if (root.visual.mode === "successFill")
                return root.theme.success;
            return "transparent";
        }
        // Shared edges are drawn once by CellGrid.
        border.width: 0
    }

    // Preloads once the lock is up, so it never delays it; a load still running when shown finishes at once.
    Loader {
        anchors.centerIn: parent
        active: visible || root.Window.active
        asynchronous: !visible
        visible: root.isShapeMode()
        sourceComponent: VectorImage {
            width: root.visual.shape === 0 ? 36 : 80
            height: root.visual.shape === 0 ? 36 : 80
            source: root.shapeSource(root.visual.shape)
            fillMode: VectorImage.PreserveAspectFit
            preferredRendererType: VectorImage.CurveRenderer
        }
    }

    Loader {
        anchors.centerIn: parent
        active: visible || root.Window.active
        asynchronous: !visible
        visible: root.visual.mode === "caretEnter"
        sourceComponent: VectorImage {
            objectName: "enterBlinker"
            width: 27
            height: 27
            source: Qt.resolvedUrl("../assets/blinker-enter-glyph.svg")
            preferredRendererType: VectorImage.CurveRenderer
        }
    }

    Loader {
        anchors.centerIn: parent
        active: root.visual.fingerprint === true
        sourceComponent: VectorImage {
            objectName: "fingerprintBlinker"
            width: 56
            height: 56
            source: Qt.resolvedUrl(root.visual.mode === "successFill" ? "../assets/fingerprint-success.svg"
                : root.visual.mode === "caretOn" ? "../assets/fingerprint.svg" : "../assets/fingerprint-off.svg")
            preferredRendererType: VectorImage.CurveRenderer
        }
    }

    Rectangle {
        width: 10
        height: 10
        radius: 5
        anchors.centerIn: parent
        color: root.visual.mode === "caretOn" ? root.theme.orangeDot : root.theme.lavender
        visible: !root.visual.fingerprint
            && (root.visual.mode === "idleDot" || root.visual.mode === "caretOn" || root.visual.mode === "caretOff")
    }

    Behavior on opacity { NumberAnimation { duration: 45 } }
}
