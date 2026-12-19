pragma ComponentBehavior: Bound

import QtQuick
import ".."

// Left side of workspaces (visual order left -> right: Clock, Battery)
Row {
    id: root

    spacing: 4
    height: Settings.workspaceHeight + 4

    // Clock: 12-hour time at rest; expands inline to reveal weekday & date on hover.
    // Clicking opens Notification History; subtle dot appears if unread notifications exist.
    Rectangle {
        id: clockPill
        implicitWidth: clockRow.implicitWidth + 14
        implicitHeight: Settings.workspaceHeight + 4
        radius: height / 2
        color: clockMouse.pressed ? Theme.pressed : clockMouse.containsMouse ? Theme.hover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 0

            // Unread notification indicator dot
            Item {
                visible: Notifications.unreadCount > 0
                width: visible ? 11 : 0
                height: clockPill.height

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.accent
                }
            }

            // Date expands smoothly to the left of time when hovered!
            ExpandableSlot {
                expanded: clockMouse.containsMouse
                contentWidth: dateRow.implicitWidth

                Row {
                    id: dateRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        text: Qt.formatDateTime(Desktop.date, Settings.dateFormat)
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "·"
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item { width: 2; height: 1 }
                }
            }

            Text {
                text: Qt.formatDateTime(Desktop.date, Settings.timeFormat)
                textFormat: Text.PlainText
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.openNotifications()
        }
    }

    // Subtle divider between Clock and Battery
    Item {
        visible: Desktop.batteryPresent
        width: 7
        height: root.height

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 12
            color: Theme.separator
        }
    }

    // Battery beside workspaces:
    // - On battery (discharging): battery level icon + percentage
    // - Connected & charging: charging icon ONLY (no number)
    // - Connected & full: plugged icon ONLY (no number)
    // Click opens Power Menu.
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
        horizontalPadding: Desktop.discharging ? 7 : 6
        onClicked: button => {
            if (button === Qt.LeftButton)
                ShellState.openPower();
        }
    }
}
