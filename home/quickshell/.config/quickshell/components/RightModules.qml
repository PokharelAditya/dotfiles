pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import ".."

// Right side of workspaces (visual order left -> right:
// [Rec indicator if recording] | Sound icon | Mic icon | ASUS Power Profile |
// Battery [left=Control Center, right=Power Menu] | Divider | Notifications bell [left=Panel, right=DND] | Tray hover drawer)
Row {
    id: root

    spacing: 2
    height: Settings.workspaceHeight + 4

    property bool trayHovered: false
    property var volWheelState: ({ acc: 0 })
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
            text: "Recording · " + CaptureService.recordTargetLabel
            shown: recMouse.containsMouse && !recMouse.pressed
        }
    }

    // 1. Sound Icon (Headphones/BT Headphones or Speakers, with distinct muted cut icons;
    // Left-click opens audio mixer, Right-click toggles mute,
    // Mouse scroll = +/-5%, Touchpad scroll (horiz left=-/right=+, vert up=+/down=-) = +/-1%)
    BarButton {
        id: volumeBtn
        icon: Desktop.audioIcon
        iconColor: (!Desktop.audioReady || Desktop.muted || Desktop.volume === 0)
            ? Theme.subtle
            : Desktop.isHeadphones
                ? Theme.accent
                : Theme.foreground
        horizontalPadding: 5
        scrollable: true
        customWheel: true
        tooltip: Desktop.audioDeviceLabel + "\n" + (Desktop.muted ? "Muted" : (Desktop.volume + "%"))
        onClicked: button => {
            if (button === Qt.LeftButton)
                Quickshell.execDetached(Settings.audioMixerCommand);
            else if (button === Qt.RightButton || button === Qt.MiddleButton)
                Desktop.toggleMute(false);
        }
        onWheelEvent: event => {
            const delta = Desktop.consumeLevelWheel(event, root.volWheelState, Settings.volumeStep, Settings.volumeTouchpadStep, 6);
            if (delta !== 0)
                Desktop.adjustVolumeBy(delta);
        }
    }

    // 2. Mic icon ONLY (on/off)
    BarButton {
        visible: Desktop.micReady
        icon: Desktop.micIcon
        iconColor: Desktop.micMuted ? Theme.subtle : Theme.foreground
        horizontalPadding: 5
        tooltip: (Desktop.source?.description || "Microphone") + "\n" + (Desktop.micMuted ? "Muted" : "Active")
        onClicked: button => {
            if (button === Qt.LeftButton || button === Qt.RightButton)
                Desktop.toggleMute(true);
        }
    }

    // 3. ASUS Power Profile icon (Left-click opens rog-control-center, Right-click cycles mode!)
    BarButton {
        visible: ProfileService.available
        icon: ProfileService.icon
        iconColor: ProfileService.profile === "performance"
            ? Theme.warning
            : ProfileService.profile === "quiet"
                ? Theme.tertiary
                : Theme.accent
        horizontalPadding: 5
        tooltip: "Power Profile · " + ProfileService.label
        onClicked: button => {
            if (button === Qt.LeftButton)
                ProfileService.openRogControl();
            else if (button === Qt.RightButton)
                ProfileService.cycle();
        }
    }

    // 4. Battery (Left-click opens Control Center, Right-click opens Power Menu!)
    // - AC & 100%: Plug icon  (no %)
    // - AC & <100%: Lightning bolt 󱐋 (no %)
    // - Discharging: Battery level icon + %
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
        tooltip: Desktop.batteryTooltip
        horizontalPadding: Desktop.discharging ? 7 : 5
        onClicked: button => {
            if (button === Qt.RightButton)
                ShellState.openPower();
            else if (button === Qt.LeftButton)
                ShellState.openControls();
        }
    }

    // Subtle divider before Notifications + System Tray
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

    // 5. Notifications Bell Icon (immediately left of system tray, after separator!)
    // Left-click opens Notifications panel, Right-click toggles Do Not Disturb!
    BarButton {
        id: notifBtn
        icon: Notifications.dnd ? "󰂛" : "󰂚"
        iconColor: ShellState.mode === "notifications"
            ? Theme.accent
            : Notifications.dnd
                ? Theme.subtle
                : Notifications.unreadCount > 0
                    ? Theme.foreground
                    : Theme.muted
        horizontalPadding: 5
        tooltip: Notifications.dnd
            ? "Notifications · DND"
            : Notifications.unreadCount > 0
                ? ("Notifications · " + Notifications.unreadCount + " unread")
                : "Notifications · All read"
        onClicked: button => {
            if (button === Qt.RightButton)
                Notifications.toggleDnd();
            else if (button === Qt.LeftButton)
                ShellState.openNotifications();
        }

        Rectangle {
            visible: Notifications.unreadCount > 0 && !Notifications.dnd
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.rightMargin: 3
            width: 5
            height: 5
            radius: 2.5
            color: Theme.accent
        }
    }

    // 6. Clean System Tray hover drawer (ONLY tray icons, zero clutter!)
    Rectangle {
        id: trayDrawer
        visible: trayWidget.count > 0
        implicitWidth: trayRow.implicitWidth + 6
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

            Item {
                width: 22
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
                    visible: root.hasAttentionTray && !root.trayOpen
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 4
                    anchors.rightMargin: 2
                    width: 5
                    height: 5
                    radius: 2.5
                    color: Theme.warning
                }
            }

            ExpandableSlot {
                expanded: root.trayOpen
                contentWidth: trayWidget.implicitWidth + 4

                Item {
                    width: trayWidget.implicitWidth + 4
                    height: root.height

                    Tray {
                        id: trayWidget
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
