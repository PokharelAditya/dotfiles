pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../.."

// Left edge performance bar (CPU usage% & temp°C, + dGPU usage%, temp°C, VRAM% if available).
// Uses the exact same gap restriction (Settings.perfBarGap) and resting bar geometry as PerfBarRight.
PanelWindow {
    id: root

    readonly property string outputName: screen ? String(screen.name) : ""
    readonly property bool isMain: outputName.length > 0 && outputName === ShellState.mainMonitorName
    readonly property bool merging: ShellState.mode === "perf"
    readonly property bool baseEnabled: StateStore.loaded && isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    readonly property real screenW: (screen && screen.width > 0) ? screen.width : ShellState.mainScreenWidth
    // Always track resting bar left edge so focus pills (media/volume/toast) & panels never cause CPU%/GPU% flicker!
    readonly property real availableWidth: Math.max(0, ShellState.mainBarLeft - Settings.edgeMargin - Settings.perfBarGap)

    // Natural tight thresholds matching actual rendered content with °C (and no temp icon at detailLevel 0!)
    readonly property real fullWidth: PerfService.dgpuAvailable ? 280 : 120
    readonly property real mediumWidth: PerfService.dgpuAvailable ? 226 : 120
    readonly property real compactWidth: PerfService.dgpuAvailable ? 134 : 74

    // 2 = full (CPU %+temp°C, GPU %+temp°C+vram), 1 = medium (drop vram), 0 = compact (<icon> <temp°C> only), -1 = hidden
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
    readonly property real measuredContentWidth: contentRow.implicitWidth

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
        readonly property real restX: Settings.edgeMargin
        readonly property real centerX: Math.round((root.screenW - width) / 2)

        x: root.slideIn
            ? restX
            : root.lastHideWasMerge
                ? centerX
                : -(width + 24)
        y: Settings.topMargin
        width: Math.min(Math.max(44, root.availableWidth), Math.max(44, contentRow.implicitWidth + 20))
        height: Settings.barHeight
        radius: height / 2
        color: Theme.panel
        border.width: 1
        border.color: pillMouse.containsMouse ? Theme.borderStrong : Theme.border
        opacity: root.pillOpacity
        clip: true

        Behavior on x {
            NumberAnimation {
                duration: root.merging ? 340 : 310
                easing.type: root.merging ? Easing.InOutCubic : Easing.OutQuart
            }
        }
        Behavior on width {
            NumberAnimation { duration: 260; easing.type: Easing.OutQuart }
        }
        Behavior on border.color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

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
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                const gesture = event.button === Qt.RightButton ? "right" : event.button === Qt.MiddleButton ? "middle" : "left";
                const action = Keybinds.barAction("perf", gesture);
                if (action === "openPerformance")
                    ShellState.openPerf();
                else if (action === "openControls")
                    ShellState.openControls();
            }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 8

            // CPU Stats: full = <> <usage%> <> <temp°C>, compact = <> <temp°C>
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
                    visible: root.detailLevel >= 1
                    text: ""
                    color: PerfService.cpuTemp >= 85 ? Theme.critical : PerfService.cpuTemp >= 70 ? Theme.warning : Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.smallFontSize + 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: PerfService.cpuTemp + "°C"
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

            // dGPU Stats: full = <󰢮> <usage%> <> <temp°C> <> <vram%>, compact = <󰢮> <temp°C>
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
                    visible: root.detailLevel >= 1
                    text: ""
                    color: PerfService.gpuTemp >= 82 ? Theme.critical : PerfService.gpuTemp >= 70 ? Theme.warning : Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.smallFontSize + 1
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: PerfService.gpuTemp + "°C"
                    color: PerfService.gpuTemp >= 82 ? Theme.critical : PerfService.gpuTemp >= 70 ? Theme.warning : Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }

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
