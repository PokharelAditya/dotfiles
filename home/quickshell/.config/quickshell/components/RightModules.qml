pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import ".."

// Right side of workspaces (visual order left -> right:
// Sound [expandable], Mic [icon only], Brightness [expandable], Tray [hover drawer])
Row {
    id: root

    spacing: 2
    height: Settings.workspaceHeight + 4

    property bool trayHovered: false
    readonly property bool trayOpen: trayHovered || ShellState.trayMenuOpen
    readonly property bool hasAttentionTray: SystemTray.items.values.some(i => i.status === Status.NeedsAttention)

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

            // Sound icon click / scroll target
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

            // Expandable volume bar + % to the right of the icon
            ExpandableSlot {
                expanded: volumeBox.expanded
                contentWidth: volDetail.implicitWidth

                Row {
                    id: volDetail
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Item { width: 2; height: 1 }

                    // Interactive volume track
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

    // 2. Mic icon ONLY (on/off, no numbers)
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

    // 4. Tray hover icon -> expands system tray icons + quick shell actions on hover!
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

            // Resting icon to reveal tray on hover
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
