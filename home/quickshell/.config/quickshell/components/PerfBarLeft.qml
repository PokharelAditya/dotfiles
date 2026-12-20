pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Left edge performance bar (CPU usage% & temp, + dGPU usage%, temp, VRAM% if available).
// Full-width click-through overlay window so the pill physically glides ALL THE WAY
// from the left edge to the screen center to merge into the expanded PerformancePanel!
PanelWindow {
    id: root

    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property bool merging: ShellState.mode === "perf"
    readonly property bool baseEnabled: isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    // Use resting bar X when modal/merging so pill width & detailLevel never jump mid-flight!
    readonly property real refBarLeft: (ShellState.modalOpen || merging) ? ShellState.barX : ShellState.mainBarLeft
    readonly property real availableWidth: Math.max(0, refBarLeft - Settings.edgeMargin - 10)
    readonly property real fullWidth: PerfService.dgpuAvailable ? 268 : 112
    readonly property real mediumWidth: PerfService.dgpuAvailable ? 206 : 112
    readonly property real compactWidth: PerfService.dgpuAvailable ? 132 : 70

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

    readonly property bool shown: baseEnabled && !merging && detailLevel >= 0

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
                // Keep pill opaque while flying across to center, then fade smoothly as it tucks into PerformancePanel!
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
    // Stay in Top layer so during merge it smoothly tucks under Island's Overlay PerformancePanel!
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
        readonly property real restX: Settings.edgeMargin
        readonly property real centerX: Math.round((root.width - width) / 2)

        // Glide ALL THE WAY to screen center when merging into PerformancePanel; slide off left edge when toggled off!
        x: root.slideIn
            ? restX
            : root.lastHideWasMerge
                ? centerX
                : -(width + 24)
        y: Settings.topMargin
        width: Math.min(Math.max(44, root.availableWidth), Math.max(44, contentRow.implicitWidth + 22))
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

            // CPU Stats (Fastfetch CPU icon  + usage% + temp icon  + temp°)
            Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: ""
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
                    text: ""
                    color: PerfService.cpuTemp >= 85 ? Theme.critical : PerfService.cpuTemp >= 70 ? Theme.warning : Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.smallFontSize + 1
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
                spacing: 4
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
                    text: ""
                    color: PerfService.gpuTemp >= 82 ? Theme.critical : PerfService.gpuTemp >= 70 ? Theme.warning : Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.smallFontSize + 1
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

                // VRAM icon (same Fastfetch memory icon ) + %
                Text {
                    visible: root.detailLevel >= 2
                    text: ""
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.smallFontSize + 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: root.detailLevel >= 2
                    text: PerfService.gpuVram + "%"
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
