pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import ".."

// Right side of workspaces (visual order left -> right:
// [Rec indicator if recording] | Sound icon | Mic icon | ASUS Power Profile |
// Battery | Divider | Tray hover drawer | Control Center Settings icon)
// Note: Brightness lives inside Control Center & triggers a sleek focus pill when adjusted!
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
            text: "Recording · " + CaptureService.recordTargetLabel
            shown: recMouse.containsMouse && !recMouse.pressed
        }
    }

    // 1. Sound Icon (Headphones/BT Headphones or Speakers, with distinct muted cut icons;
    // Left-click opens audio mixer, Right-click toggles mute, Scroll adjusts volume & triggers focus pill!)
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
        tooltip: Desktop.audioDeviceLabel + "\n" + (Desktop.muted ? "Muted" : (Desktop.volume + "%"))
        onClicked: button => {
            if (button === Qt.LeftButton)
                Quickshell.execDetached(Settings.audioMixerCommand);
            else if (button === Qt.RightButton || button === Qt.MiddleButton)
                Desktop.toggleMute(false);
        }
        onScrolled: steps => Desktop.adjustVolume(steps)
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

    // 3. ASUS Power Profile icon ONLY (via asusd.service D-Bus, click to cycle)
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
                ProfileService.cycle();
        }
    }

    // 4. Battery (click opens Power Menu)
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
            if (button === Qt.LeftButton)
                ShellState.openPower();
        }
    }

    // Subtle divider before Tray + Control Center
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

    // 5. Clean System Tray hover drawer (ONLY tray icons, zero clutter!)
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

    // 6. Single Control Center Settings Icon (opens Control Center box panel!)
    BarButton {
        id: controlCenterBtn
        icon: "󰒓"
        iconColor: ShellState.mode === "controls"
            ? Theme.accent
            : CaptureService.recording
                ? Theme.recording
                : Theme.muted
        horizontalPadding: 6
        tooltip: "Control Center"
        onClicked: button => {
            if (button === Qt.RightButton)
                ShellState.openNotifications();
            else if (button === Qt.LeftButton)
                ShellState.openControls();
        }

        // Subtle unread notification or recording dot
        Rectangle {
            visible: Notifications.unreadCount > 0 || CaptureService.recording
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.rightMargin: 4
            width: 5
            height: 5
            radius: 2.5
            color: CaptureService.recording ? Theme.recording : Theme.accent
        }
    }
}
