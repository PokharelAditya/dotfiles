pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Single-timeline horizontal reveal slot: width & opacity are both driven by one
// unified `progress` animation so text, sliders, tray icons, and the island pill
// move in exact 1:1 lockstep with zero clipping or lag.
Item {
    id: root

    property bool expanded: false
    property bool alignRight: false
    property real contentWidth: container.childrenRect.width
    property real progress: expanded ? 1 : 0
    default property alias content: container.data

    Behavior on progress {
        NumberAnimation {
            duration: root.expanded ? Settings.animationDuration : 210
            easing.type: root.expanded ? Easing.OutQuart : Easing.InOutCubic
        }
    }

    implicitWidth: contentWidth * progress
    implicitHeight: Settings.workspaceHeight + 4
    clip: true
    visible: progress > 0.001

    Item {
        id: container
        anchors.verticalCenter: parent.verticalCenter
        x: root.alignRight ? (root.width - width) : 0
        width: root.contentWidth
        height: root.height
        opacity: Math.max(0, Math.min(1, (root.progress - 0.12) / 0.88))
    }
}
