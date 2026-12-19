pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import ".."

// Right side of workspaces (visual order left -> right:
// [Rec indicator if recording] | Sound [expandable] | Mic | Brightness [expandable] |
// ASUS Power Profile [icon only] | Battery | Divider | Tray hover drawer)
Row {
    id: root

    spacing: 2
    height: Settings.workspaceHeight + 4

    property bool trayHovered: false
    readonly property bool trayOpen: trayHovered || ShellState.trayMenuOpen
    readonly property bool hasAttentionTray: SystemTray.items.values.some(i => i && i.status === Status.NeedsAttention)

    Timer {
        id: trayCloseTimer
        interval: Settings.trayHoverCloseMs
        onTriggered: root.trayHovered = false
    }

    function enterTray(): void {
        trayCloseTimer.stop();
        trayHovered = true;
    }

    function leaveTray(): void {
        trayCloseTimer.restart();
    }

    // 0. Live Screen Recording Indicator (visible ONLY while recording!)
    Rectangle {
        id: recPill
        visible: CaptureService.recording
        implicitWidth: recRow.implicitWidth + 12
        implicitHeight: root.height - 2
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: Qt.alpha(Theme.recording, 0.22)
        border.width: 1
        border.color: Qt.alpha(Theme.recording, 0.55)

        Row {
            id: recRow
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                id: recDot
                width: 7
                height: 7
                radius: 3.5
                color: Theme.recording
                anchors.verticalCenter: parent.verticalCenter

                SequentialAnimation on opacity {
                    running: CaptureService.recording
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.25; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                }
            }

            Text {
                text: CaptureService.recordElapsedText
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: Settings.smallFontSize + 1
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: recMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: CaptureService.stopRecording()
        }

        Hint {
            target: recPill
            text: "Recording " + CaptureService.recordTargetLabel + "\nClick to stop & save"
            shown: recMouse.containsMouse && !recMouse.pressed
        }
    }

    // 1. Sound icon + expandable slider/percentage on hover or volume change
    Rectangle {
        id: volumeBox
        readonly property bool expanded: Desktop.volumeOsdActive || volHover.hovered || volSliderMouse.pressed

        implicitWidth: volRow.implicitWidth + 10
        implicitHeight: root.height
        radius: height / 2
        color: expanded ? Theme.hover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        HoverHandler {
            id: volHover
        }

        Row {
            id: volRow
            anchors.centerIn: parent
            spacing: 0

            Item {
                id: volIconTarget
                width: 24
                height: root.height

                Text {
                    anchors.centerIn: parent
                    text: Desktop.audioIcon
                    color: Desktop.muted ? Theme.subtle : Theme.foreground
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize
                }

                MouseArea {
                    id: volIconMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    property real wheelRem: 0
                    onClicked: event => {
                        if (event.button === Qt.LeftButton)
                            Quickshell.execDetached(Settings.audioMixerCommand);
                        else
                            Desktop.toggleMute(false);
                    }
                    onWheel: event => {
                        wheelRem += event.angleDelta.y / 120;
                        const steps = Math.trunc(wheelRem);
                        if (steps !== 0) {
                            wheelRem -= steps;
                            Desktop.adjustVolume(steps);
                        }
                        event.accepted = true;
                    }
                }
            }

            ExpandableSlot {
                expanded: volumeBox.expanded
                contentWidth: volDetail.implicitWidth

                Row {
                    id: volDetail
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Item { width: 2; height: 1 }

                    Item {
                        id: volTrack
                        width: 64
                        height: root.height

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 4
                            radius: 2
                            color: Theme.sliderTrack

                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, Desktop.muted ? 0 : Desktop.volume / 100))
                                height: parent.height
                                radius: 2
                                color: Desktop.muted ? Theme.subtle : Theme.sliderFill

                                Behavior on width {
                                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        MouseArea {
                            id: volSliderMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            property real wheelRem: 0
                            function apply(xPos: real): void {
                                Desktop.setVolumePercent(Math.max(0, Math.min(100, xPos / volTrack.width * 100)));
                            }
                            onPressed: event => apply(event.x)
                            onPositionChanged: event => {
                                if (pressed)
                                    apply(event.x);
                            }
                            onWheel: event => {
                                wheelRem += event.angleDelta.y / 120;
                                const steps = Math.trunc(wheelRem);
                                if (steps !== 0) {
                                    wheelRem -= steps;
                                    Desktop.adjustVolume(steps);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        text: Desktop.muted ? "Mute" : Desktop.volume + "%"
                        textFormat: Text.PlainText
                        color: Desktop.muted ? Theme.subtle : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: Font.Medium
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item { width: 2; height: 1 }
                }
            }
        }
    }

    // 2. Mic icon ONLY (on/off)
    BarButton {
        visible: Desktop.micReady
        icon: Desktop.micIcon
        iconColor: Desktop.micMuted ? Theme.subtle : Theme.foreground
        horizontalPadding: 5
        tooltip: (Desktop.source?.description || "Microphone") + "\n" + (Desktop.micMuted ? "Muted" : "Active") + " · click to toggle"
        onClicked: button => {
            if (button === Qt.LeftButton || button === Qt.RightButton)
                Desktop.toggleMute(true);
        }
    }

    // 3. Brightness icon + expandable slider/percentage on hover or change
    Rectangle {
        id: brightBox
        visible: Desktop.brightnessReady
        readonly property bool expanded: Desktop.brightnessOsdActive || brightHover.hovered || brightSliderMouse.pressed

        implicitWidth: brightRow.implicitWidth + 10
        implicitHeight: root.height
        radius: height / 2
        color: expanded ? Theme.hover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        HoverHandler {
            id: brightHover
        }

        Row {
            id: brightRow
            anchors.centerIn: parent
            spacing: 0

            Item {
                width: 24
                height: root.height

                Text {
                    anchors.centerIn: parent
                    text: Desktop.brightnessIcon
                    color: Theme.foreground
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize
                }

                MouseArea {
                    anchors.fill: parent
                    property real wheelRem: 0
                    onWheel: event => {
                        wheelRem += event.angleDelta.y / 120;
                        const steps = Math.trunc(wheelRem);
                        if (steps !== 0) {
                            wheelRem -= steps;
                            Desktop.adjustBrightness(steps);
                        }
                        event.accepted = true;
                    }
                }
            }

            ExpandableSlot {
                expanded: brightBox.expanded
                contentWidth: brightDetail.implicitWidth

                Row {
                    id: brightDetail
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Item { width: 2; height: 1 }

                    Item {
                        id: brightTrack
                        width: 64
                        height: root.height

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 4
                            radius: 2
                            color: Theme.sliderTrack

                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, Desktop.brightness / 100))
                                height: parent.height
                                radius: 2
                                color: Theme.sliderFill

                                Behavior on width {
                                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        MouseArea {
                            id: brightSliderMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            property real wheelRem: 0
                            function apply(xPos: real): void {
                                Desktop.setBrightnessPercent(Math.max(1, Math.min(100, Math.round(xPos / brightTrack.width * 100))));
                            }
                            onPressed: event => apply(event.x)
                            onPositionChanged: event => {
                                if (pressed)
                                    apply(event.x);
                            }
                            onWheel: event => {
                                wheelRem += event.angleDelta.y / 120;
                                const steps = Math.trunc(wheelRem);
                                if (steps !== 0) {
                                    wheelRem -= steps;
                                    Desktop.adjustBrightness(steps);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        text: Desktop.brightness + "%"
                        textFormat: Text.PlainText
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: Font.Medium
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item { width: 2; height: 1 }
                }
            }
        }
    }

    // 4. ASUS Power Profile icon ONLY (via asusd.service D-Bus, click to cycle)
    BarButton {
        visible: ProfileService.available
        icon: ProfileService.icon
        iconColor: ProfileService.profile === "performance"
            ? Theme.warning
            : ProfileService.profile === "quiet"
                ? Theme.tertiary
                : Theme.accent
        horizontalPadding: 5
        tooltip: "Power Profile · " + ProfileService.label + "\nClick to switch"
        onClicked: button => {
            if (button === Qt.LeftButton)
                ProfileService.cycle();
        }
    }

    // 5. Battery (moved right of power profile icon; click opens Power Menu)
    BarButton {
        visible: Desktop.batteryPresent
        icon: Desktop.batteryIcon
        text: Desktop.discharging ? Desktop.batteryPercent + "%" : ""
        iconColor: Desktop.batteryCritical
            ? Theme.critical
            : Desktop.charging
                ? Theme.accent
                : Theme.muted
        foreground: Desktop.batteryCritical ? Theme.critical : Theme.foreground
        tooltip: Desktop.batteryTooltip + "\nClick for Power Menu"
        horizontalPadding: Desktop.discharging ? 7 : 5
        onClicked: button => {
            if (button === Qt.LeftButton)
                ShellState.openPower();
        }
    }

    // Subtle divider before Tray Drawer
    Item {
        width: 7
        height: root.height

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 12
            color: Theme.separator
        }
    }

    // 6. Tray hover icon -> expands system tray icons + quick shell actions on hover!
    Rectangle {
        id: trayDrawer
        implicitWidth: trayRow.implicitWidth + 8
        implicitHeight: root.height
        radius: height / 2
        color: root.trayOpen ? Theme.hover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        HoverHandler {
            onHoveredChanged: {
                if (hovered)
                    root.enterTray();
                else
                    root.leaveTray();
            }
        }

        Row {
            id: trayRow
            anchors.centerIn: parent
            spacing: 0

            // Resting chevron (plus subtle unread notification dot if any!)
            Item {
                width: 24
                height: root.height

                Text {
                    anchors.centerIn: parent
                    text: "󰅂"
                    color: root.trayOpen ? Theme.accent : Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: Settings.iconSize + 1
                    rotation: root.trayOpen ? 180 : 0

                    Behavior on rotation {
                        NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Settings.fastAnimationDuration }
                    }
                }

                Rectangle {
                    visible: (root.hasAttentionTray || Notifications.unreadCount > 0) && !root.trayOpen
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 4
                    anchors.rightMargin: 2
                    width: 5
                    height: 5
                    radius: 2.5
                    color: root.hasAttentionTray ? Theme.warning : Theme.accent
                }
            }

            ExpandableSlot {
                expanded: root.trayOpen
                contentWidth: trayContent.implicitWidth

                Row {
                    id: trayContent
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Tray {
                        id: trayWidget
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item {
                        visible: trayWidget.count > 0
                        width: 7
                        height: root.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: 1
                            height: 12
                            color: Theme.separator
                        }
                    }

                    // Switch Main Bar Monitor (shown when >1 monitor is connected)
                    BarButton {
                        visible: Quickshell.screens.length > 1
                        icon: "󰍹"
                        iconColor: Theme.muted
                        horizontalPadding: 5
                        tooltip: "Main Bar Monitor: " + ShellState.mainMonitorName + "\nClick to move main bar to next monitor"
                        onClicked: ShellState.cycleMainMonitor()
                    }

                    BarButton {
                        icon: "󰄀"
                        iconColor: CaptureService.recording ? Theme.recording : Theme.muted
                        horizontalPadding: 5
                        tooltip: "Screenshot & Screen Recorder"
                        onClicked: ShellState.openCapture("screenshot")
                    }

                    BarButton {
                        icon: "󰅌"
                        iconColor: Theme.muted
                        horizontalPadding: 5
                        tooltip: "Clipboard & Emojis"
                        onClicked: ShellState.openClipboard("text")
                    }

                    BarButton {
                        icon: "󰃬"
                        iconColor: Theme.muted
                        horizontalPadding: 5
                        tooltip: "Calculator"
                        onClicked: ShellState.openCalculator()
                    }

                    BarButton {
                        icon: "󱎫"
                        iconColor: ScreenTimeService.timerRunning ? Theme.accent : Theme.muted
                        horizontalPadding: 5
                        tooltip: "Timer & Screen Time"
                        onClicked: ShellState.openTimer("timer")
                    }

                    BarButton {
                        icon: "󰀻"
                        iconColor: Theme.muted
                        horizontalPadding: 5
                        tooltip: "App Launcher"
                        onClicked: ShellState.openLauncher("apps")
                    }

                    BarButton {
                        icon: Notifications.dnd ? "󰂛" : "󰂚"
                        iconColor: Notifications.unreadCount > 0 ? Theme.accent : Theme.muted
                        horizontalPadding: 5
                        tooltip: "Notifications (" + Notifications.count + ")"
                        onClicked: ShellState.openNotifications()
                    }

                    BarButton {
                        icon: "⏻"
                        iconColor: Theme.muted
                        horizontalPadding: 5
                        tooltip: "Power Menu"
                        onClicked: ShellState.openPower()
                    }
                }
            }
        }
    }
}
