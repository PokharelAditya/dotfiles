pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Left edge performance bar (CPU usage% & temp, + dGPU usage%, temp, VRAM% if available).
// Slides in from the left edge when toggled on; dynamically compacts to temps-only
// when the centered main bar expands and reduces available space!
PanelWindow {
    id: root

    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property bool shouldShow: isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    // Responsive available width to the left of the centered main bar
    readonly property real availableWidth: Math.max(0, ShellState.mainBarLeft - Settings.edgeMargin - 10)
    readonly property real fullWidth: fullRow.implicitWidth + 20
    readonly property real mediumWidth: mediumRow.implicitWidth + 20
    readonly property real compactWidth: compactRow.implicitWidth + 16

    // 2 = full (CPU %+temp, GPU %+temp+vram), 1 = medium (drop vram), 0 = compact (temps only), -1 = hidden
    readonly property int detailLevel: {
        if (availableWidth >= fullWidth)
            return 2;
        if (PerfService.dgpuAvailable && availableWidth >= mediumWidth)
            return 1;
        if (availableWidth >= compactWidth)
            return 0;
        return -1;
    }

    readonly property bool shown: shouldShow && detailLevel >= 0
    readonly property real pillWidth: detailLevel === 2 ? fullWidth : detailLevel === 1 ? mediumWidth : compactWidth

    property bool windowShown: false

    onShownChanged: {
        if (shown) {
            hideTimer.stop();
            windowShown = true;
            slideIn = true;
        } else {
            slideIn = false;
            hideTimer.restart();
        }
    }

    property bool slideIn: false

    Timer {
        id: hideTimer
        interval: 280
        onTriggered: {
            if (!root.shown)
                root.windowShown = false;
        }
    }

    visible: windowShown
    anchors.top: true
    anchors.left: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.max(120, Math.ceil(pillWidth + Settings.edgeMargin + 16))
    implicitHeight: Settings.barReservedHeight
    color: Theme.transparent
    WlrLayershell.namespace: "quickshell-island"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Region {
        id: pillMask
        item: pill
        radius: Math.round(pill.radius)
    }
    mask: pillMask

    // Off-screen measurement rows (for exact responsive breakpoints with zero jitter)
    Row {
        id: fullRow
        visible: false
        spacing: 10
        Text { text: "󰻠 100% 99°"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
        Text { visible: PerfService.dgpuAvailable; text: "󰢮 100% 99° 100%"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
    }
    Row {
        id: mediumRow
        visible: false
        spacing: 10
        Text { text: "󰻠 100% 99°"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
        Text { visible: PerfService.dgpuAvailable; text: "󰢮 100% 99°"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
    }
    Row {
        id: compactRow
        visible: false
        spacing: 8
        Text { text: "󰻠 99°"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
        Text { visible: PerfService.dgpuAvailable; text: "󰢮 99°"; font.family: Theme.fontFamily; font.pixelSize: Settings.fontSize - 1 }
    }

    Rectangle {
        id: pill
        x: root.slideIn ? Settings.edgeMargin : -(width + 20)
        y: Settings.topMargin
        width: Math.min(root.availableWidth, Math.max(44, contentRow.implicitWidth + 20))
        height: Settings.barHeight
        radius: height / 2
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: root.slideIn ? 1 : 0
        clip: true

        Behavior on x {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 200 }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 8

            // CPU Stats
            Row {
                spacing: 5
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: "󰻠"
                    color: PerfService.cpuTemp >= 85 ? Theme.critical : Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize - 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: root.detailLevel >= 1
                    text: PerfService.cpuUsage + "%"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: PerfService.cpuTemp + "°"
                    color: PerfService.cpuTemp >= 85 ? Theme.critical : PerfService.cpuTemp >= 70 ? Theme.warning : Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Divider (only if dGPU available)
            Rectangle {
                visible: PerfService.dgpuAvailable
                width: 1
                height: 12
                color: Theme.separator
                anchors.verticalCenter: parent.verticalCenter
            }

            // dGPU Stats (hidden completely if MUX/dGPU is off/unavailable!)
            Row {
                visible: PerfService.dgpuAvailable
                spacing: 5
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: "󰢮"
                    color: PerfService.gpuTemp >= 82 ? Theme.critical : Theme.tertiary
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize - 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: root.detailLevel >= 1
                    text: PerfService.gpuUsage + "%"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: PerfService.gpuTemp + "°"
                    color: PerfService.gpuTemp >= 82 ? Theme.critical : PerfService.gpuTemp >= 70 ? Theme.warning : Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: root.detailLevel >= 2
                    text: "· " + PerfService.gpuVram + "%"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
