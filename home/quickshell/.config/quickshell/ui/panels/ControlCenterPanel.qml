pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import "../.."

// Expanded Control Center Panel:
// Large horizontal sliders for Volume and Brightness
// plus clean 3x3 tools grid.
FocusScope {
    id: root

    property var volWheelState: ({ acc: 0 })
    property var brightWheelState: ({ acc: 0 })

    readonly property real desiredHeight: Math.ceil(mainCol.implicitHeight + 32)

    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (Keybinds.isClose("controls", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    readonly property var tools: [
        {
            id: "capture",
            icon: "󰄀",
            label: "Capture",
            sub: CaptureService.recording ? ("Rec " + CaptureService.recordElapsedText) : "Shot & Rec",
            active: CaptureService.recording,
            danger: CaptureService.recording,
            tone: CaptureService.recording ? Theme.recording : Theme.accent
        },
        {
            id: "clipboard",
            icon: "󰅌",
            label: "Clipboard",
            sub: "History & Emoji",
            active: false,
            danger: false,
            tone: Theme.tertiary
        },
        {
            id: "calculator",
            icon: "󰃬",
            label: "Calculator",
            sub: StateStore.calcLastAnswer !== "0" ? ("= " + StateStore.calcLastAnswer) : "Quick math",
            active: false,
            danger: false,
            tone: Theme.secondary
        },
        {
            id: "timer",
            icon: "󱎫",
            label: "Timer",
            sub: ScreenTimeService.timerRunning ? ScreenTimeService.timerText : "Screen time",
            active: ScreenTimeService.timerRunning,
            danger: false,
            tone: Theme.warning
        },
        {
            id: "notifications",
            icon: "󰂚",
            label: "Notifications",
            sub: Notifications.unreadCount > 0 ? (Notifications.unreadCount + " unread") : "All read",
            active: Notifications.unreadCount > 0,
            danger: false,
            tone: Theme.accent
        },
        {
            id: "launcher",
            icon: "󰀻",
            label: "Launcher",
            sub: "Apps & Windows",
            active: false,
            danger: false,
            tone: Theme.tertiary
        },
        {
            id: "perf",
            icon: "󰘚",
            label: "Performance",
            sub: PerfService.active ? (PerfService.cpuUsage + "% · " + PerfService.cpuTemp + "°C") : "Telemetry",
            active: false,
            danger: false,
            tone: Theme.warning
        },
        {
            id: "dnd",
            icon: Notifications.dnd ? "󰂛" : "󰖔",
            label: "Do Not Disturb",
            sub: Notifications.dnd ? "Enabled" : "Off",
            active: Notifications.dnd,
            danger: false,
            tone: Theme.secondary
        },
        {
            id: "power",
            icon: "󰐥",
            label: "Power",
            sub: "Lock & Session",
            active: false,
            danger: true,
            tone: Theme.critical
        }
    ]

    function triggerTool(toolId: string): void {
        if (toolId === "capture") ShellState.openCapture("screenshot");
        else if (toolId === "clipboard") ShellState.openClipboard("text");
        else if (toolId === "calculator") ShellState.openCalculator();
        else if (toolId === "timer") ShellState.openTimer("timer");
        else if (toolId === "notifications") ShellState.openNotifications();
        else if (toolId === "launcher") ShellState.openLauncher("apps");
        else if (toolId === "perf") ShellState.openPerf();
        else if (toolId === "dnd") Notifications.toggleDnd();
        else if (toolId === "power") ShellState.openPower();
    }

    // Seamless top-edge atmospheric wash (follows active profile, zero hard circle edge!)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 96
        opacity: 0.14
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: ProfileService.profile === "performance"
                    ? Theme.warning
                    : ProfileService.profile === "quiet"
                        ? Theme.tertiary
                        : Theme.accent
            }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 16
        spacing: 12
        z: 1

        // Header
        Item {
            width: parent.width
            height: 28

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    text: "󰒓"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "Control Center"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize + 1
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // ASUS Power Profile quick-pill (Left-click cycles, Right-click opens rog-control-center)
                Rectangle {
                    visible: ProfileService.available
                    width: profRow.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: profMouse.pressed ? Theme.pressed : profMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: profMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: profMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        id: profRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: ProfileService.icon
                            color: ProfileService.profile === "performance"
                                ? Theme.warning
                                : ProfileService.profile === "quiet"
                                    ? Theme.tertiary
                                    : Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: ProfileService.label
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: profMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => {
                            if (event.button === Qt.RightButton) {
                                ShellState.closeOverlay();
                                ProfileService.openRogControl();
                            } else {
                                ProfileService.cycle();
                            }
                        }
                    }
                }

                // Main Monitor Switcher (only shown when >1 display is connected)
                Rectangle {
                    visible: Quickshell.screens.length > 1
                    width: monRow.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: monMouse.pressed ? Theme.pressed : monMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: monMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: monMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        id: monRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰍹"; color: Theme.accent; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: ShellState.mainMonitorName; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                    }

                    MouseArea {
                        id: monMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.cycleMainMonitor()
                    }
                }

                // Close button
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: closeMouse.pressed ? Theme.pressed : closeMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    scale: closeMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.closeOverlay()
                    }
                }
            }
        }

        // === LARGE HORIZONTAL SLIDERS (Volume & Brightness) ===
        Column {
            width: parent.width
            spacing: 8

            // 1. Volume Large Horizontal Slider
            ClippingRectangle {
                id: volSliderCard
                width: parent.width
                height: 44
                radius: 14
                color: Theme.inputSurface
                border.width: 1
                border.color: volDragArea.containsMouse || volDragArea.pressed ? Theme.borderStrong : Theme.border
                contentUnderBorder: false

                Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                readonly property real ratio: Desktop.muted ? 0 : Math.max(0, Math.min(1, Desktop.volume / 100.0))
                property real displayRatio: ratio
                Behavior on displayRatio {
                    enabled: !volDragArea.pressed
                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
                    onWheel: event => {
                        const v = Keybinds.scroll.volume;
                        const d = Desktop.consumeLevelWheel(event, root.volWheelState, v.mouseStep, v.touchpadStep, v.touchpadThreshold);
                        if (d !== 0)
                            Desktop.adjustVolumeBy(d);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * volSliderCard.displayRatio
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Desktop.muted ? Qt.alpha(Theme.subtle, 0.14) : Qt.alpha(Theme.accent, 0.16) }
                        GradientStop { position: 1.0; color: Desktop.muted ? Qt.alpha(Theme.subtle, 0.22) : Qt.alpha(Theme.accent, 0.34) }
                    }

                    Rectangle {
                        visible: parent.width > 6 && !Desktop.muted
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 4
                        width: 3
                        height: 22
                        radius: 1.5
                        color: Theme.accent
                    }
                }

                MouseArea {
                    id: volDragArea
                    anchors.fill: parent
                    anchors.leftMargin: 38
                    anchors.rightMargin: 36
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function apply(xPos: real): void {
                        const pct = Math.max(0, Math.min(100, (xPos / Math.max(1, width)) * 100));
                        Desktop.setVolumePercent(pct);
                    }

                    onPressed: event => apply(event.x)
                    onPositionChanged: event => {
                        if (pressed)
                            apply(event.x);
                    }
                    onWheel: event => {
                        const v = Keybinds.scroll.volume;
                        const d = Desktop.consumeLevelWheel(event, root.volWheelState, v.mouseStep, v.touchpadStep, v.touchpadThreshold);
                        if (d !== 0)
                            Desktop.adjustVolumeBy(d);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 10
                    color: muteBtnMouse.containsMouse ? Theme.hover : Qt.alpha(Desktop.muted ? Theme.subtle : Theme.accent, 0.14)

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                    Text {
                        anchors.centerIn: parent
                        text: Desktop.audioIcon
                        color: Desktop.muted ? Theme.subtle : Theme.accent
                        font.family: Theme.iconFont
                        font.pixelSize: 16
                    }

                    MouseArea {
                        id: muteBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Desktop.toggleMute(false)
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 45
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Volume"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.right: mixerBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Desktop.muted ? "Muted" : (Desktop.volume + "%")
                    color: Desktop.muted ? Theme.subtle : Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                    font.weight: Font.Bold
                }

                Rectangle {
                    id: mixerBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 9
                    color: mixerMouse.containsMouse ? Theme.hover : Theme.transparent

                    Text {
                        anchors.centerIn: parent
                        text: "󰓃"
                        color: mixerMouse.containsMouse ? Theme.accent : Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: mixerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.closeOverlay();
                            Quickshell.execDetached(Settings.audioMixerCommand);
                        }
                    }
                }
            }

            // 2. Display Brightness Large Horizontal Slider
            ClippingRectangle {
                id: brightSliderCard
                visible: Desktop.brightnessReady
                width: parent.width
                height: 44
                radius: 14
                color: Theme.inputSurface
                border.width: 1
                border.color: brightDragArea.containsMouse || brightDragArea.pressed ? Theme.borderStrong : Theme.border
                contentUnderBorder: false

                Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                readonly property real ratio: Math.max(0, Math.min(1, Desktop.brightness / 100.0))
                property real displayRatio: ratio
                Behavior on displayRatio {
                    enabled: !brightDragArea.pressed
                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
                    onWheel: event => {
                        const b = Keybinds.scroll.brightness;
                        const d = Desktop.consumeLevelWheel(event, root.brightWheelState, b.mouseStep, b.touchpadStep, b.touchpadThreshold);
                        if (d !== 0)
                            Desktop.adjustBrightnessBy(d);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * brightSliderCard.displayRatio
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.alpha(Theme.warning, 0.14) }
                        GradientStop { position: 1.0; color: Qt.alpha(Theme.warning, 0.30) }
                    }

                    Rectangle {
                        visible: parent.width > 6
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 4
                        width: 3
                        height: 22
                        radius: 1.5
                        color: Theme.warning
                    }
                }

                MouseArea {
                    id: brightDragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function apply(xPos: real): void {
                        const pct = Math.max(1, Math.min(100, Math.round((xPos / Math.max(1, width)) * 100)));
                        Desktop.setBrightnessPercent(pct);
                    }

                    onPressed: event => apply(event.x)
                    onPositionChanged: event => {
                        if (pressed)
                            apply(event.x);
                    }
                    onWheel: event => {
                        const b = Keybinds.scroll.brightness;
                        const d = Desktop.consumeLevelWheel(event, root.brightWheelState, b.mouseStep, b.touchpadStep, b.touchpadThreshold);
                        if (d !== 0)
                            Desktop.adjustBrightnessBy(d);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 10
                    color: Qt.alpha(Theme.warning, 0.14)

                    Text {
                        anchors.centerIn: parent
                        text: Desktop.brightnessIcon
                        color: Theme.warning
                        font.family: Theme.iconFont
                        font.pixelSize: 16
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 45
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Brightness"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: Desktop.brightness + "%"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                    font.weight: Font.Bold
                }
            }
        }

        // === TOOLS GRID (3x3) ===
        Grid {
            width: parent.width
            columns: 3
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: root.tools

                ClippingRectangle {
                    id: tile
                    required property var modelData
                    readonly property bool hovered: tileMouse.containsMouse

                    width: (parent.width - 16) / 3
                    height: 78
                    radius: 14
                    contentUnderBorder: false
                    color: tileMouse.pressed
                        ? Theme.pressed
                        : modelData.danger && (modelData.active || hovered)
                            ? Theme.dangerSurface
                            : modelData.active
                                ? Theme.chipActive
                                : hovered
                                    ? Theme.hover
                                    : Theme.chipSurface
                    border.width: 1
                    border.color: modelData.danger && (modelData.active || hovered)
                        ? Theme.dangerBorder
                        : (modelData.active || hovered)
                            ? Qt.alpha(modelData.tone, 0.45)
                            : Theme.border
                    scale: tileMouse.pressed ? Theme.pressedScale : hovered ? 1.02 : 1.0

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    // Subtle top-edge semantic tint on hover/active
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 30
                        opacity: (tile.modelData.active || tile.hovered) ? 0.16 : 0.0
                        Behavior on opacity { NumberAnimation { duration: Settings.fastAnimationDuration } }
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: tile.modelData.tone }
                            GradientStop { position: 1.0; color: Theme.transparent }
                        }
                    }

                    // Active micro-dot indicator on live tiles (Recording, Timer, Unread, DND)
                    Rectangle {
                        visible: tile.modelData.active
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 8
                        anchors.rightMargin: 8
                        width: 6
                        height: 6
                        radius: 3
                        color: tile.modelData.danger ? Theme.recording : tile.modelData.tone
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: 4

                        // Centered soft icon badge with subtle per-tool semantic tone
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 30
                            height: 30
                            radius: 10
                            color: Qt.alpha(
                                tile.modelData.tone,
                                (tile.modelData.active || tile.hovered) ? 0.22 : 0.11
                            )

                            Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                            Text {
                                anchors.centerIn: parent
                                text: tile.modelData.icon
                                color: (tile.modelData.active || tile.hovered || tile.modelData.danger)
                                    ? tile.modelData.tone
                                    : Qt.tint(Theme.foreground, Qt.alpha(tile.modelData.tone, 0.35))
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                                scale: tile.hovered ? 1.10 : 1.0
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: tile.modelData.label
                            color: tile.modelData.danger && (tile.modelData.active || tile.hovered)
                                ? Theme.critical
                                : Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                            font.weight: Font.DemiBold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: tile.modelData.sub
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.triggerTool(tile.modelData.id)
                    }
                }
            }
        }
    }
}
