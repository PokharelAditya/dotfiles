pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../.."

// Right edge performance bar (left -> right: CPU fan RPM, GPU fan RPM [if dGPU available], Memory %).
// Uses the exact same gap restriction (Settings.perfBarGap) and screen width calculation as PerfBarLeft.
PanelWindow {
    id: root

    readonly property string outputName: screen ? String(screen.name) : ""
    readonly property bool isMain: outputName.length > 0 && outputName === ShellState.mainMonitorName
    readonly property bool merging: ShellState.mode === "perf"
    readonly property bool baseEnabled: StateStore.loaded && isMain && ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked

    readonly property bool hasCpuFan: PerfService.cpuFan >= 0
    readonly property bool hasGpuFan: PerfService.dgpuAvailable && PerfService.gpuFan >= 0
    readonly property bool hasAnyFan: hasCpuFan || hasGpuFan

    // Always use the output's true logical width (NEVER root.width, which defaults to ~100px while hidden and causes a deadlock!)
    readonly property real screenW: (screen && screen.width > 0) ? screen.width : ShellState.mainScreenWidth
    readonly property real availableWidth: Math.max(0, (screenW - Settings.edgeMargin) - ShellState.mainBarRight - Settings.perfBarGap)

    readonly property real fullWidth: hasAnyFan ? (hasCpuFan && hasGpuFan ? 198 : 138) : 0
    readonly property real mediumWidth: hasAnyFan ? (hasCpuFan && hasGpuFan ? 182 : 128) : 0
    readonly property real compactWidth: 68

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
    readonly property real measuredContentWidth: contentRow.implicitWidth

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
        readonly property real restX: root.screenW - width - Settings.edgeMargin
        readonly property real centerX: Math.round((root.screenW - width) / 2)

        x: root.slideIn
            ? restX
            : root.lastHideWasMerge
                ? centerX
                : (root.screenW + 24)
        y: Settings.topMargin
        width: Math.min(Math.max(54, root.availableWidth), Math.max(54, contentRow.implicitWidth + 20))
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

            // CPU Fan RPM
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

            // GPU Fan RPM (only when dGPU is available)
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

            // Memory usage %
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
