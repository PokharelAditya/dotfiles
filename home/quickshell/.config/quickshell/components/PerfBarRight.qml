pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Right edge performance bar (left -> right: CPU fan RPM, GPU fan RPM [if dGPU available], Memory %).
// Full-width click-through overlay window so the pill physically glides ALL THE WAY
// from the right edge to the screen center to merge into the expanded PerformancePanel!
PanelWindow {
    id: root

    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property bool merging: ShellState.mode === "perf"
    readonly property bool baseEnabled: isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    readonly property bool hasCpuFan: PerfService.cpuFan >= 0
    readonly property bool hasGpuFan: PerfService.dgpuAvailable && PerfService.gpuFan >= 0
    readonly property bool hasAnyFan: hasCpuFan || hasGpuFan

    // Use resting bar Right when modal/merging so pill width & detailLevel never jump mid-flight!
    readonly property real screenW: root.width > 0 ? root.width : ShellState.mainScreenWidth
    readonly property real refBarRight: (ShellState.modalOpen || merging) ? (ShellState.barX + ShellState.barWidth) : ShellState.mainBarRight
    readonly property real availableWidth: Math.max(0, (screenW - Settings.edgeMargin) - refBarRight - 10)

    readonly property real fullWidth: (hasCpuFan ? 66 : 0) + (hasGpuFan ? 62 : 0) + 66 + 22
    readonly property real mediumWidth: (hasCpuFan ? 50 : 0) + (hasGpuFan ? 46 : 0) + 60 + 18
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

    readonly property bool shown: baseEnabled && !merging && detailLevel >= 0

    function formatRpm(rpm: int, shortFmt: bool): string {
        if (rpm < 0)
            return "--";
        if (shortFmt && rpm >= 1000)
            return (rpm / 1000).toFixed(1) + "k";
        return String(rpm);
    }

    property bool windowShown: shown
    property bool slideIn: shown
    property bool lastHideWasMerge: false
    property real pillOpacity: shown ? 1 : 0

    onShownChanged: {
        if (shown) {
            hideTimer.stop();
            mergeFadeAnim.stop();
            windowShown = true;
            slideIn = true;
            revealFadeAnim.restart();
        } else {
            lastHideWasMerge = merging;
            slideIn = false;
            revealFadeAnim.stop();
            if (merging && baseEnabled && detailLevel >= 0) {
                mergeFadeAnim.restart();
                hideTimer.interval = 340;
            } else {
                mergeFadeAnim.stop();
                pillOpacity = 0;
                hideTimer.interval = 260;
            }
            hideTimer.restart();
        }
    }

    SequentialAnimation {
        id: mergeFadeAnim
        PauseAnimation { duration: 170 }
        NumberAnimation {
            target: root
            property: "pillOpacity"
            to: 0
            duration: 140
            easing.type: Easing.InCubic
        }
    }

    NumberAnimation {
        id: revealFadeAnim
        target: root
        property: "pillOpacity"
        to: 1
        duration: 170
        easing.type: Easing.OutCubic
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
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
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
    Region {
        id: emptyMask
        x: 0; y: 0; width: 0; height: 0
    }
    mask: root.shown ? pillMask : emptyMask

    Rectangle {
        id: pill
        readonly property real restX: root.width - width - Settings.edgeMargin
        readonly property real centerX: Math.round((root.width - width) / 2)

        // Glide ALL THE WAY to screen center when merging into PerformancePanel; slide off right edge when toggled off!
        x: root.slideIn
            ? restX
            : root.lastHideWasMerge
                ? centerX
                : (root.width + 24)
        y: Settings.topMargin
        width: Math.min(Math.max(54, root.availableWidth), Math.max(54, contentRow.implicitWidth + 22))
        height: Settings.barHeight
        radius: height / 2
        // Keep dark glass Theme.panel always so hover NEVER blinks transparent!
        color: Theme.panel
        border.width: 1
        border.color: pillMouse.containsMouse ? Theme.borderStrong : Theme.border
        opacity: root.pillOpacity
        clip: true

        Behavior on x {
            NumberAnimation {
                duration: root.merging ? 300 : 280
                easing.type: root.merging ? Easing.InOutCubic : Easing.OutCubic
            }
        }
        Behavior on border.color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        // Smooth hover highlight overlay (never replaces Theme.panel opacity!)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: pillMouse.pressed ? Theme.pressed : pillMouse.containsMouse ? Theme.hover : Theme.transparent

            Behavior on color {
                ColorAnimation { duration: Settings.fastAnimationDuration }
            }
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.openPerf()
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

            // Memory usage % (Fastfetch memory icon , always shown even in compact mode!)
            Row {
                spacing: 5
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: ""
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
