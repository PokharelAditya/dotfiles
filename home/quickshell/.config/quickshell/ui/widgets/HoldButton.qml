pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Keyboard confirmation requires an uninterrupted hold; a pointer click is
// immediate. Stopping the animation on focus loss never confirms the action.
Rectangle {
    id: root

    required property Item panel
    property bool danger: false
    property int heldKey: -1
    property real progress: 0
    readonly property bool holding: heldKey >= 0
    readonly property bool highlighted: holding || mouse.containsMouse
    readonly property bool canHold: visible && enabled && panel.activeFocus
    readonly property color tone: danger ? Theme.critical : Theme.accent
    signal confirmed()

    radius: 14
    color: highlighted ? Qt.alpha(tone, holding ? 0.22 : 0.13) : Theme.chipSurface
    border.width: 1
    border.color: highlighted ? Qt.alpha(tone, 0.45) : Theme.transparent
    scale: holding || mouse.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

    function begin(key: int): void {
        if (!canHold || holding || key <= 0)
            return;
        heldKey = key;
        fill.start();
    }

    function cancel(): void {
        fill.stop();
        heldKey = -1;
        progress = 0;
    }

    function releaseKey(event: var): void {
        if (!event.isAutoRepeat && heldKey > 0 && event.key === heldKey) {
            cancel();
            event.accepted = true;
        }
    }

    onCanHoldChanged: { if (!canHold && holding) cancel(); }

    NumberAnimation {
        id: fill
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: Settings.confirmHoldMs
        onFinished: {
            const confirm = root.canHold && root.holding;
            root.cancel();
            if (confirm)
                root.confirmed();
        }
    }

    Rectangle {
        visible: root.holding
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height > 40 ? 8 : 3
        width: parent.width - 24
        height: root.height > 40 ? 3 : 2
        radius: height / 2
        color: Qt.alpha(root.tone, 0.18)

        Rectangle {
            width: parent.width * root.progress
            height: parent.height
            radius: parent.radius
            color: root.tone
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.cancel();
            if (root.canHold)
                root.confirmed();
        }
    }
}
