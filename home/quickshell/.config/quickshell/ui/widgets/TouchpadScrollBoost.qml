pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Compensates for Hyprland's low touchpad scroll_factor (0.25) inside QML
// ListView / GridView / Flickable panels while leaving mouse wheel completely untouched!
WheelHandler {
    id: root

    property Flickable flickable: parent as Flickable
    property bool horizontal: false
    property real touchpadMultiplier: Keybinds.scroll.panelTouchpadBoost

    acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse

    onWheel: event => {
        if (!flickable || !Desktop.isTouchpadWheel(event)) {
            event.accepted = false;
            return;
        }
        if (horizontal) {
            const px = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
            const ax = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
            const delta = (px !== 0 ? px : (ax / 3.0)) * touchpadMultiplier;
            const maxX = Math.max(0, flickable.contentWidth - flickable.width);
            flickable.contentX = Math.max(0, Math.min(maxX, flickable.contentX - delta));
        } else {
            const py = event.pixelDelta.y;
            const ay = event.angleDelta.y;
            const delta = (py !== 0 ? py : (ay / 3.0)) * touchpadMultiplier;
            const maxY = Math.max(0, flickable.contentHeight - flickable.height);
            flickable.contentY = Math.max(0, Math.min(maxY, flickable.contentY - delta));
        }
        event.accepted = true;
    }
}
