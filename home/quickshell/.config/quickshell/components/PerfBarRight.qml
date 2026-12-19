pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Right edge performance bar (left -> right: CPU fan RPM, GPU fan RPM [if dGPU available], Memory %).
// Slides in from the right edge when toggled on; dynamically compacts to Memory % only
// when the centered main bar expands and reduces available space!
PanelWindow {
    id: root

    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property bool shouldShow: isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    readonly property bool hasCpuFan: PerfService.cpuFan >= 0
    readonly property bool hasGpuFan: PerfService.dgpuAvailable && PerfService.gpuFan >= 0
    readonly property bool hasAnyFan: hasCpuFan || hasGpuFan

    // Responsive available width to the right of the centered main bar
    readonly property real screenW: ShellState.mainScreenWidth
    readonly property real availableWidth: Math.max(0, (screenW - Settings.edgeMargin) - ShellState.mainBarRight - 10)

    readonly property real fullWidth: (hasCpuFan ? 66 : 0) + (hasGpuFan ? 62 : 0) + 64 + 20
    readonly property real mediumWidth: (hasCpuFan ? 50 : 0) + (hasGpuFan ? 46 : 0) + 58 + 18
    readonly property real compactWidth: 74

    // 2 = full RPM + mem%, 1 = compact k-RPM + mem%, 0 = mem% only, -1 = hidden
    readonly property int detailLevel: {
        if (hasAnyFan && availableWidth >= fullWidth)
            return 2;
        if (hasAnyFan && availableWidth >= mediumWidth)
            return 1;
        if (availableWidth >= compactWidth)
            return 0;
        return -1;
    }

    readonly property bool shown: shouldShow && detailLevel >= 0

    function formatRpm(rpm: int, shortFmt: bool): string {
        if (rpm < 0)
            return "--";
        if (shortFmt && rpm >= 1000)
            return (rpm / 1000).toFixed(1) + "k";
        return String(rpm);
    }

    property bool windowShown: false
    property bool slideIn: false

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
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.max(120, Math.ceil(pill.width + Settings.edgeMargin + 20))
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

    Rectangle {
        id: pill
        x: root.slideIn ? (root.width - width - Settings.edgeMargin) : (root.width + 20)
        y: Settings.topMargin
        width: Math.min(root.availableWidth, Math.max(54, contentRow.implicitWidth + 20))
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

            // CPU Fan RPM (left of GPU fan & memory)
            Row {
                visible: root.detailLevel >= 1 && root.hasCpuFan
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: "󰈐"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize - 2
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.formatRpm(PerfService.cpuFan, root.detailLevel === 1)
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // GPU Fan RPM (only shown when dGPU is available!)
            Row {
                visible: root.detailLevel >= 1 && root.hasGpuFan
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: "󰈐"
                    color: Theme.tertiary
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize - 2
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.formatRpm(PerfService.gpuFan, root.detailLevel === 1)
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Divider before Memory %
            Rectangle {
                visible: root.detailLevel >= 1 && root.hasAnyFan
                width: 1
                height: 12
                color: Theme.separator
                anchors.verticalCenter: parent.verticalCenter
            }

            // Memory usage % (always shown even in compact mode!)
            Row {
                spacing: 5
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: "󰍛"
                    color: PerfService.memUsage >= 88 ? Theme.critical : Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize - 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: PerfService.memUsage + "%"
                    color: PerfService.memUsage >= 88 ? Theme.critical : Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
