pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import "../.."
import "../widgets"

// Two-tab panel: [Timer / Stopwatch] and [Screen Time (Daily / Weekly Avg / Monthly Avg / Per-App)]
FocusScope {
    id: root

    property bool stopwatchMode: false
    property string timeRange: "today"
    readonly property var rangeApps: {
        if (!isScreenTime) return [];
        void ScreenTimeService.statsRevision;
        return ScreenTimeService.appsForPeriod(timeRange);
    }
    readonly property real rangeTotal: timeRange === "month" ? ScreenTimeService.monthlyTotalSec
        : timeRange === "week" ? ScreenTimeService.weeklyTotalSec : ScreenTimeService.todayTotalSec
    readonly property real desiredHeight: {
        if (isScreenTime)
            return Settings.timerHeight;
        if (stopwatchMode) {
            const laps = ScreenTimeService.stopwatchLaps.length;
            if (laps === 0)
                return 250;
            return Math.min(Settings.timerHeight, 256 + Math.min(6, laps) * 32);
        }
        return 320;
    }

    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (Keybinds.isClose("timer", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    readonly property bool isScreenTime: ShellState.timerTab === "screentime"

    // The stopwatch uses absolute timestamps. Only repaint tenths on its own tab.
    Timer {
        interval: 100
        repeat: true
        triggeredOnStart: true
        running: root.enabled && root.stopwatchMode && !root.isScreenTime && ScreenTimeService.stopwatchRunning
        onTriggered: ScreenTimeService.nowMs = Date.now()
    }

    // Seamless top-edge accent wash (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 92
        opacity: 0.13
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.isScreenTime ? Theme.tertiary : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12
        z: 1

        // Top Header + Main Tabs (Timer & Stopwatch | Screen Time)
        Item {
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [
                        { id: "timer", label: "Timer / Stopwatch", icon: "󱎫" },
                        { id: "screentime", label: "Screen Time", icon: "󰄧" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: ShellState.timerTab === modelData.id
                        width: tRow.implicitWidth + 18
                        height: 28
                        radius: 14
                        color: active ? Theme.chipActive : tMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : tMouse.containsMouse ? Theme.border : Theme.transparent

                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                        Row {
                            id: tRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: modelData.icon; color: active ? Theme.accent : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 14 }
                            Text { text: modelData.label; color: active ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: active ? Font.DemiBold : Font.Medium }
                        }

                        MouseArea {
                            id: tMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.timerTab = modelData.id
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Reset button on Screen Time tab
                Rectangle {
                    visible: root.isScreenTime
                    width: rstTxt.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: rstMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface
                    border.width: 1
                    border.color: rstMouse.containsMouse ? Theme.dangerBorder : Theme.border

                    Text {
                        id: rstTxt
                        anchors.centerIn: parent
                        text: "Reset Today"
                        color: rstMouse.containsMouse ? Theme.critical : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: rstMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ScreenTimeService.clearToday()
                    }
                }

                // Close button
                Rectangle {
                    width: 26; height: 26; radius: 13
                    color: timerCloseM.pressed ? Theme.pressed : timerCloseM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea { id: timerCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.closeOverlay() }
                }
            }
        }

        // === TAB 1: TIMER & STOPWATCH ===
        Column {
            visible: !root.isScreenTime
            width: parent.width
            height: parent.height - 46
            spacing: 12

            // Sub-toggle: Countdown | Stopwatch
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8

                Repeater {
                    model: [
                        { sw: false, label: "Countdown Timer" },
                        { sw: true, label: "Stopwatch" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: root.stopwatchMode === modelData.sw
                        width: subTxt.implicitWidth + 20
                        height: 26
                        radius: 13
                        color: active ? Theme.chipActive : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : Theme.border

                        Text {
                            id: subTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            color: active ? Theme.accent : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.stopwatchMode = modelData.sw
                        }
                    }
                }
            }

            // A) Countdown Timer View
            Column {
                visible: !root.stopwatchMode
                width: parent.width
                spacing: 14

                ClippingRectangle {
                    width: parent.width
                    height: 116
                    radius: 18
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: ScreenTimeService.timerRunning ? Theme.borderStrong : Theme.border
                    contentUnderBorder: false

                    // Animated accent progress wash clipped pixel-perfectly to card corners
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * (ScreenTimeService.timerTotalSec > 0 ? ScreenTimeService.timerRemainingSec / ScreenTimeService.timerTotalSec : 0)
                        opacity: ScreenTimeService.timerRunning ? 0.16 : 0.08
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.55) }
                            GradientStop { position: 1.0; color: Theme.accent }
                        }
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ScreenTimeService.timerText
                            color: ScreenTimeService.timerRunning ? Theme.accent : Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: 48
                            font.weight: Font.Light
                            font.letterSpacing: 1.5
                        }

                        // Progress bar
                        ClippingRectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 248
                            height: 5
                            radius: 2.5
                            color: Theme.sliderTrack
                            contentUnderBorder: false

                            Rectangle {
                                width: parent.width * (ScreenTimeService.timerTotalSec > 0 ? ScreenTimeService.timerRemainingSec / ScreenTimeService.timerTotalSec : 0)
                                height: parent.height
                                radius: 2.5
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.6) }
                                    GradientStop { position: 1.0; color: Theme.accent }
                                }
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }

                // Quick Presets
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Repeater {
                        model: [
                            { label: "1m", sec: 60 },
                            { label: "5m", sec: 300 },
                            { label: "10m", sec: 600 },
                            { label: "15m", sec: 900 },
                            { label: "25m", sec: 1500 },
                            { label: "45m", sec: 2700 },
                            { label: "+1m", sec: -1 }
                        ]

                        Rectangle {
                            required property var modelData
                            readonly property bool selected: modelData.sec > 0 && ScreenTimeService.timerTotalSec === modelData.sec
                            width: pTxt.implicitWidth + 16
                            height: 28
                            radius: 14
                            color: selected ? Theme.chipActive : pMouse.containsMouse ? Theme.hover : Theme.chipSurface
                            border.width: 1
                            border.color: selected ? Theme.borderStrong : pMouse.containsMouse ? Theme.borderStrong : Theme.border
                            scale: pMouse.pressed ? Theme.pressedScale : 1
                            Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                            Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                            Text {
                                id: pTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                color: selected ? Theme.accent : Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: selected ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: pMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.sec < 0)
                                        ScreenTimeService.setTimerPreset(ScreenTimeService.timerTotalSec + 60);
                                    else
                                        ScreenTimeService.setTimerPreset(modelData.sec);
                                }
                            }
                        }
                    }
                }

                // Start / Pause / Reset controls
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Rectangle {
                        id: startTimerBtn
                        width: 144
                        height: 38
                        radius: 19
                        color: Theme.accent
                        scale: startTM.pressed ? Theme.pressedScale : startTM.containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: ScreenTimeService.timerRunning ? "󰏤" : "󰐊"
                                color: Theme.accentText
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: ScreenTimeService.timerRunning ? "Pause" : "Start Timer"
                                color: Theme.accentText
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: startTM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ScreenTimeService.toggleTimer()
                        }
                    }

                    Rectangle {
                        width: 100
                        height: 38
                        radius: 19
                        color: resetTM.pressed ? Theme.pressed : resetTM.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: resetTM.containsMouse ? Theme.borderStrong : Theme.border
                        scale: resetTM.pressed ? Theme.pressedScale : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text { text: "󰑐"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: "Reset"
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: resetTM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ScreenTimeService.resetTimer()
                        }
                    }
                }
            }

            // B) Stopwatch View
            Column {
                visible: root.stopwatchMode
                width: parent.width
                height: parent.height - 40
                spacing: 12

                ClippingRectangle {
                    width: parent.width
                    height: 92
                    radius: 18
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: ScreenTimeService.stopwatchRunning ? Theme.borderStrong : Theme.border
                    contentUnderBorder: false

                    // Subtle top accent wash while stopwatch runs (clean rounded clipping!)
                    Rectangle {
                        anchors.fill: parent
                        opacity: ScreenTimeService.stopwatchRunning ? 0.14 : 0
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: Theme.accent }
                            GradientStop { position: 1.0; color: Theme.transparent }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: ScreenTimeService.stopwatchText
                        color: ScreenTimeService.stopwatchRunning ? Theme.accent : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 42
                        font.weight: Font.Light
                        font.letterSpacing: 1.2
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Rectangle {
                        width: 118; height: 36; radius: 18
                        color: Theme.accent
                        scale: swStartM.pressed ? Theme.pressedScale : swStartM.containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: ScreenTimeService.stopwatchRunning ? "󰏤" : "󰐊"; color: Theme.accentText; font.family: Theme.iconFont; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: ScreenTimeService.stopwatchRunning ? "Pause" : "Start"; color: Theme.accentText; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: swStartM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.toggleStopwatch() }
                    }

                    Rectangle {
                        width: 84; height: 36; radius: 18
                        color: swLapM.pressed ? Theme.pressed : swLapM.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1; border.color: swLapM.containsMouse ? Theme.borderStrong : Theme.border
                        scale: swLapM.pressed ? Theme.pressedScale : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Text { anchors.centerIn: parent; text: "Lap"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { id: swLapM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.lapStopwatch() }
                    }

                    Rectangle {
                        width: 84; height: 36; radius: 18
                        color: swRstM.pressed ? Theme.pressed : swRstM.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1; border.color: swRstM.containsMouse ? Theme.borderStrong : Theme.border
                        scale: swRstM.pressed ? Theme.pressedScale : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Text { anchors.centerIn: parent; text: "Reset"; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { id: swRstM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.resetStopwatch() }
                    }
                }

                ListView {
                    visible: ScreenTimeService.stopwatchLaps.length > 0
                    width: parent.width
                    height: Math.max(36, parent.height - 152)
                    clip: true
                    spacing: 4
                    model: ScreenTimeService.stopwatchLaps

                    TouchpadScrollBoost {}

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 28
                        radius: 8
                        color: Theme.chipSurface

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Lap #" + modelData.index
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.time
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }

        // === TAB 2: SCREEN TIME ===
        Column {
            visible: root.isScreenTime
            width: parent.width
            height: parent.height - 46
            spacing: 10

            // Summary Row: Today | Weekly Daily Avg | Monthly Daily Avg
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        { label: "Today", val: ScreenTimeService.formatDuration(ScreenTimeService.todayTotalSec), sub: "Active now: " + (ScreenTimeService.currentApp || "-") },
                        { label: "Weekly Avg", val: ScreenTimeService.formatDuration(ScreenTimeService.weeklyAvgSec), sub: "7d total: " + ScreenTimeService.formatDuration(ScreenTimeService.weeklyTotalSec) },
                        { label: "Monthly Avg", val: ScreenTimeService.formatDuration(ScreenTimeService.monthlyAvgSec), sub: "30d total: " + ScreenTimeService.formatDuration(ScreenTimeService.monthlyTotalSec) }
                    ]

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 16) / 3
                        height: 68
                        radius: 14
                        color: Theme.chipSurface
                        border.width: 1
                        border.color: Theme.border

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 14
                            spacing: 2

                            Text {
                                text: modelData.label
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: modelData.val
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                text: modelData.sub
                                elide: Text.ElideRight
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }

            // 7-Day Mini Bar Chart
            Rectangle {
                width: parent.width
                height: 78
                radius: 14
                color: Theme.chipSurface
                border.width: 1
                border.color: Theme.border

                readonly property int maxDaySec: {
                    let m = 60;
                    const arr = ScreenTimeService.last7Days;
                    for (let i = 0; i < arr.length; i++)
                        if (arr[i].seconds > m) m = arr[i].seconds;
                    return m;
                }

                Row {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    Repeater {
                        model: ScreenTimeService.last7Days

                        Item {
                            required property var modelData
                            required property int index
                            width: (parent.width - 36) / 7
                            height: parent.height

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: dayLbl.top
                                anchors.bottomMargin: 4
                                width: 18
                                height: Math.max(5, Math.round((modelData.seconds / parent.parent.parent.maxDaySec) * 38))
                                radius: 5
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: index === 6 ? Theme.accent : Qt.alpha(Theme.accent, 0.58) }
                                    GradientStop { position: 1.0; color: index === 6 ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.22) }
                                }
                                Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            }

                            Text {
                                id: dayLbl
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                text: modelData.label
                                color: index === 6 ? Theme.foreground : Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: index === 6 ? Font.DemiBold : Font.Normal
                            }
                        }
                    }
                }
            }

            Row {
                spacing: 6
                Repeater {
                    model: ["today", "week", "month"]
                    Rectangle {
                        required property string modelData
                        readonly property bool active: root.timeRange === modelData
                        width: rngTxt.implicitWidth + 18
                        height: 26
                        radius: 13
                        color: active ? Theme.chipActive : rngM.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : Theme.border

                        Text {
                            id: rngTxt
                            anchors.centerIn: parent
                            text: modelData === "today" ? "Today" : modelData === "week" ? "7 days" : "30 days"
                            color: active ? Theme.accent : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: active ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            id: rngM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.timeRange = modelData
                        }
                    }
                }
            }

            // Per-app breakdown for the selected period.
            Item {
                width: parent.width
                height: parent.height - 208

                Text {
                    anchors.centerIn: parent
                    visible: root.rangeApps.length === 0
                    text: "Tracking active apps automatically..."
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                ListView {
                    anchors.fill: parent
                    clip: true
                    spacing: 6
                    model: root.rangeApps

                    TouchpadScrollBoost {}

                    delegate: Rectangle {
                        id: appRow
                        required property var modelData
                        readonly property real pct: root.rangeTotal > 0
                            ? Math.min(1, modelData.seconds / root.rangeTotal)
                            : 0
                        width: ListView.view.width
                        height: 36
                        radius: 10
                        color: Theme.chipSurface

                        Column {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.topMargin: 5
                            spacing: 4

                            Item {
                                width: parent.width
                                height: 16

                                Text {
                                    anchors.left: parent.left
                                    text: appRow.modelData.app
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                Text {
                                    anchors.right: parent.right
                                    text: ScreenTimeService.formatDuration(appRow.modelData.seconds) + " · " + Math.round(appRow.pct * 100) + "%"
                                    color: Theme.muted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }
                            }

                            ClippingRectangle {
                                width: parent.width
                                height: 4
                                radius: 2
                                color: Theme.sliderTrack
                                contentUnderBorder: false

                                Rectangle {
                                    width: Math.max(appRow.pct > 0 ? 4 : 0, parent.width * appRow.pct)
                                    height: parent.height
                                    radius: 2
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.55) }
                                        GradientStop { position: 1.0; color: Theme.accent }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
