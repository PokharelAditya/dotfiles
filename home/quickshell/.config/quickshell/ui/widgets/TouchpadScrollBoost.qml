pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Compensates for Hyprland's low touchpad scroll_factor (0.25) inside QML
// ListView / GridView / Flickable panels. Set mouseStep to also handle wheel notches.
WheelHandler {
    id: root

    property Flickable flickable: parent as Flickable
    property bool horizontal: false
    property real touchpadMultiplier: Keybinds.scroll.panelTouchpadBoost
    property real mouseStep: 0

    acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
    target: null

    function scrollBy(pixels: real): void {
        if (!flickable || !pixels)
            return;
        if (flickable.flicking)
            flickable.cancelFlick();
        // ListView's origin can move when variable-height rows are recycled.
        const start = horizontal ? flickable.originX : flickable.originY;
        const span = horizontal ? flickable.contentWidth - flickable.width : flickable.contentHeight - flickable.height;
        const pos = (horizontal ? flickable.contentX : flickable.contentY) + pixels;
        const clamped = Math.max(start, Math.min(start + Math.max(0, span), pos));
        if (horizontal)
            flickable.contentX = clamped;
        else
            flickable.contentY = clamped;
    }

    onWheel: event => {
        const touchpad = Desktop.isTouchpadWheel(event);
        if (!flickable || (!touchpad && !mouseStep)) {
            event.accepted = false;
            return;
        }
        const pixel = horizontal && event.pixelDelta.x ? event.pixelDelta.x : event.pixelDelta.y;
        const angle = horizontal && event.angleDelta.x ? event.angleDelta.x : event.angleDelta.y;
        scrollBy(touchpad ? -(pixel || angle / 3) * touchpadMultiplier : -Math.sign(angle) * mouseStep);
        event.accepted = true;
    }
}
