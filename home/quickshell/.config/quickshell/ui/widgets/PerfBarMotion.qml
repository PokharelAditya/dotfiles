pragma ComponentBehavior: Bound

import QtQuick

// One reversible timeline for startup, reload, panel merges and bar toggles.
// Animated values deliberately have no binding to `shown`: that binding used
// to set opacity to zero immediately on the first merge after a reload.
Item {
    id: root

    required property bool shown
    property bool mapped: false
    property real progress: 0
    readonly property real pillOpacity: Math.max(0, Math.min(1, (progress - 0.08) / 0.62))
    property bool awaitingFrame: false
    property bool initialized: false

    function animate(): void {
        travel.stop();
        travel.to = shown ? 1 : 0;
        travel.duration = Math.max(1, 360 * Math.abs(travel.to - progress));
        travel.start();
    }

    function sync(): void {
        if (!initialized)
            return;
        if (shown && !mapped) {
            mapped = true;
            firstFrame.frames = 0;
            awaitingFrame = true;
        } else if (!shown && awaitingFrame) {
            awaitingFrame = false;
            mapped = false;
        } else if (mapped) {
            animate();
        }
    }

    onShownChanged: sync()
    Component.onCompleted: { initialized = true; sync(); }

    // A freshly mapped layer must have a frame clock before animating.
    FrameAnimation {
        id: firstFrame
        property int frames: 0
        running: root.awaitingFrame
        onTriggered: {
            if (++frames >= 2) {
                root.awaitingFrame = false;
                root.animate();
            }
        }
    }

    NumberAnimation {
        id: travel
        target: root
        property: "progress"
        easing.type: Easing.InOutCubic
        onFinished: { if (!root.shown) root.mapped = false; }
    }
}
