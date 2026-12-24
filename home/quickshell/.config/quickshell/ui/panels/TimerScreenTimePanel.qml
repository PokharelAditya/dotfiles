pragma ComponentBehavior: Bound

import QtQuick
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

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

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
                        border.color: active ? Theme.borderStrong : Theme.transparent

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

            // Reset button on Screen Time tab
            Rectangle {
                visible: root.isScreenTime
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: rstTxt.implicitWidth + 14
                height: 26
                radius: 13
                color: rstMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface

                Text {
                    id: rstTxt
                    anchors.centerIn: parent
                    text: "Reset Today"
                    color: rstMouse.containsMouse ? Theme.critical : Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: rstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ScreenTimeService.clearToday()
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

                Rectangle {
                    width: parent.width
                    height: 118
                    radius: 18
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: ScreenTimeService.timerRunning ? Theme.borderStrong : Theme.border
                    clip: true

                    // Animated accent progress wash under the countdown
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * (ScreenTimeService.timerTotalSec > 0 ? ScreenTimeService.timerRemainingSec / ScreenTimeService.timerTotalSec : 0)
                        color: Theme.accent
                        opacity: ScreenTimeService.timerRunning ? 0.14 : 0.06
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
                            font.pixelSize: 46
                            font.weight: Font.Light
                            font.letterSpacing: 1.5
                        }

                        // Progress bar
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 240
                            height: 5
                            radius: 2.5
                            color: Theme.sliderTrack

                            Rectangle {
                                width: parent.width * (ScreenTimeService.timerTotalSec > 0 ? ScreenTimeService.timerRemainingSec / ScreenTimeService.timerTotalSec : 0)
                                height: parent.height
                                radius: 2.5
                                color: Theme.accent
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
                            width: pTxt.implicitWidth + 16
                            height: 28
                            radius: 14
                            color: pMouse.containsMouse ? Theme.hover : Theme.chipSurface
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                id: pTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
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
                            width: 132
                            height: 38
                            radius: 19
                            color: Theme.accent
                            scale: startTM.pressed ? Theme.pressedScale : startTM.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: ScreenTimeService.timerRunning ? "Pause" : "Start Timer"
                                color: Theme.accentText
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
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
                        width: 96
                        height: 38
                        radius: 19
                        color: resetTM.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Medium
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
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: 92
                    radius: 18
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: ScreenTimeService.stopwatchRunning ? Theme.borderStrong : Theme.border
                    clip: true

                    // Subtle breathing accent pulse while stopwatch runs
                    Rectangle {
                        anchors.centerIn: parent
                        width: 260
                        height: 92
                        radius: 46
                        color: Theme.accent
                        opacity: ScreenTimeService.stopwatchRunning ? 0.11 : 0
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                        SequentialAnimation on scale {
                            running: root.visible && root.stopwatchMode && !root.isScreenTime && ScreenTimeService.stopwatchRunning
                            loops: Animation.Infinite
                            NumberAnimation { to: 1.08; duration: 900; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.95; duration: 900; easing.type: Easing.InOutSine }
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
                        width: 112; height: 36; radius: 18
                        color: Theme.accent
                        scale: swStartM.pressed ? Theme.pressedScale : swStartM.containsMouse ? 1.03 : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Text { anchors.centerIn: parent; text: ScreenTimeService.stopwatchRunning ? "Pause" : "Start"; color: Theme.accentText; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Bold }
                        MouseArea { id: swStartM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.toggleStopwatch() }
                    }

                    Rectangle {
                        width: 84; height: 36; radius: 18
                        color: Theme.chipSurface; border.width: 1; border.color: Theme.border
                        Text { anchors.centerIn: parent; text: "Lap"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.lapStopwatch() }
                    }

                    Rectangle {
                        width: 84; height: 36; radius: 18
                        color: Theme.chipSurface; border.width: 1; border.color: Theme.border
                        Text { anchors.centerIn: parent; text: "Reset"; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ScreenTimeService.resetStopwatch() }
                    }
                }

                ListView {
                    width: parent.width
                    height: Math.max(80, parent.height - 150)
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
                                width: 16
                                height: Math.max(4, Math.round((modelData.seconds / parent.parent.parent.maxDaySec) * 38))
                                radius: 4
                                color: index === 6 ? Theme.accent : Qt.alpha(Theme.accent, 0.45)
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
                    BarButton {
                        required property string modelData
                        text: modelData === "today" ? "Today" : modelData === "week" ? "7 days" : "30 days"
                        foreground: root.timeRange === modelData ? Theme.accent : Theme.muted
                        onClicked: root.timeRange = modelData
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

                            Rectangle {
                                width: parent.width
                                height: 4
                                radius: 2
                                color: Theme.sliderTrack

                                Rectangle {
                                    width: parent.width * appRow.pct
                                    height: parent.height
                                    radius: 2
                                    color: Theme.accent
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
