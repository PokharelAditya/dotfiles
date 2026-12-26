pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "../.."
import "../widgets"

FocusScope {
    id: root

    // Deterministic height so expanding into Notifications never jumps mid-animation!
    readonly property real desiredHeight: {
        const header = 56;
        if (Notifications.count === 0)
            return header + 148;
        const measured = listView.contentHeight > 10 ? listView.contentHeight + 12 : Notifications.count * 84;
        const body = Math.min(Settings.notificationHistoryMaxHeight - header - 20, measured);
        return Math.min(Settings.notificationHistoryMaxHeight, header + body + 18);
    }

    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (Keybinds.matches("notifications", "scrollDown", event)) {
            scroll.scrollBy(Keybinds.scroll.notifications.keyStepPx);
        } else if (Keybinds.matches("notifications", "scrollUp", event)) {
            scroll.scrollBy(-Keybinds.scroll.notifications.keyStepPx);
        } else if (Keybinds.matches("notifications", "toggleDnd", event)) {
            if (!event.isAutoRepeat)
                Notifications.toggleDnd();
        } else if (Keybinds.matches("notifications", "clearAll", event)) {
            if (!event.isAutoRepeat)
                clearButton.begin(event.key);
        } else if (Keybinds.isClose("notifications", event)) {
            ShellState.closeOverlay();
        } else {
            return;
        }
        event.accepted = true;
    }
    Keys.onReleased: event => clearButton.releaseKey(event)

    // Seamless top-edge accent wash (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 84
        opacity: 0.13
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Notifications.dnd ? Theme.secondary : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        z: 1

        // Header
        Item {
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    text: "󰂚"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "Notifications"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize + 2
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: Notifications.count > 0
                    height: 20
                    width: Math.max(22, totalLbl.implicitWidth + 10)
                    radius: 10
                    color: Theme.chipActive
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: totalLbl
                        anchors.centerIn: parent
                        text: Notifications.count
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize
                        font.weight: Font.Bold
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // DND Toggle
                Rectangle {
                    height: 28
                    width: dndRow.implicitWidth + 16
                    radius: 14
                    color: Notifications.dnd ? Theme.chipActive : dndMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: Notifications.dnd ? Theme.borderStrong : Theme.transparent

                    Row {
                        id: dndRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: Notifications.dnd ? "󰂛" : "󰂚"
                            color: Notifications.dnd ? Theme.accent : Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "DND"
                            color: Notifications.dnd ? Theme.foreground : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifications.toggleDnd()
                    }
                }

                // Clear All button
                HoldButton {
                    id: clearButton
                    panel: root
                    danger: true
                    visible: Notifications.count > 0
                    enabled: ShellState.mode === "notifications" && !ShellState.locked
                    height: 28
                    width: clearLbl.implicitWidth + 18
                    onConfirmed: Notifications.clearAll()

                    Text {
                        id: clearLbl
                        anchors.centerIn: parent
                        text: "Clear All"
                        color: clearButton.highlighted ? Theme.critical : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize
                        font.weight: Font.Medium
                    }
                }

                BarButton {
                    icon: "󰅖"
                    iconColor: Theme.subtle
                    horizontalPadding: 5
                    onClicked: ShellState.closeOverlay()
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.separator
        }

        // Notification list or empty state
        Item {
            width: parent.width
            height: Math.max(80, parent.height - 52)

            ListView {
                id: listView
                anchors.fill: parent
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                model: Notifications.history

                delegate: ClippingRectangle {
                    id: card
                    required property var modelData
                    readonly property bool isCritical: modelData.urgency === NotificationUrgency.Critical

                    width: listView.width
                    height: Math.max(66, cardCol.implicitHeight + 20)
                    radius: 14
                    color: cardMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: isCritical ? Theme.dangerBorder : cardMouse.containsMouse ? Theme.borderStrong : Theme.border
                    contentUnderBorder: false

                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Subtle left urgency/accent indicator bar
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        color: card.isCritical ? Theme.critical : Qt.alpha(Theme.accent, 0.55)
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.RightButton
                        onClicked: Notifications.dismiss(card.modelData.uid)
                    }

                    Row {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 10
                            color: Theme.inputSurface
                            anchors.top: parent.top

                            IconImage {
                                id: cardIcon
                                anchors.centerIn: parent
                                implicitSize: 22
                                source: card.modelData.iconSource || ""
                                visible: source.toString() !== "" && status !== Image.Error
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !cardIcon.visible
                                text: card.isCritical ? "󰀪" : "󰂚"
                                color: card.isCritical ? Theme.critical : Theme.accent
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                            }
                        }

                        Column {
                            id: cardCol
                            width: parent.width - 76
                            spacing: 2

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    text: card.modelData.appName
                                    textFormat: Text.PlainText
                                    color: card.isCritical ? Theme.critical : Theme.accent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Settings.smallFontSize
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: "· " + Notifications.relativeTime(card.modelData.timestamp, Desktop.date)
                                    color: Theme.subtle
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Settings.smallFontSize
                                }
                            }

                            Text {
                                width: parent.width
                                text: card.modelData.summary
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: Font.DemiBold
                            }

                            Text {
                                visible: text.length > 0
                                width: parent.width
                                text: card.modelData.body
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize + 1
                            }

                            Flow {
                                visible: (card.modelData.actions?.length ?? 0) > 0
                                width: parent.width
                                spacing: 6
                                topPadding: 4

                                Repeater {
                                    model: card.modelData.actions ?? []

                                    Rectangle {
                                        id: hActBtn
                                        required property var modelData
                                        height: 22
                                        width: hActLbl.implicitWidth + 14
                                        radius: 7
                                        color: hActMouse.containsMouse ? Theme.chipActive : Theme.inputSurface

                                        Text {
                                            id: hActLbl
                                            anchors.centerIn: parent
                                            text: hActBtn.modelData.text || "Open"
                                            textFormat: Text.PlainText
                                            color: Theme.foreground
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Settings.smallFontSize
                                        }

                                        MouseArea {
                                            id: hActMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Notifications.invokeAction(card.modelData.uid, hActBtn.modelData.idx)
                                        }
                                    }
                                }
                            }
                        }

                        BarButton {
                            anchors.top: parent.top
                            icon: "󰅖"
                            iconColor: Theme.subtle
                            horizontalPadding: 4
                            onClicked: Notifications.dismiss(card.modelData.uid)
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                visible: Notifications.count === 0
                spacing: 6

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Notifications.dnd ? "󰂛" : "󰂚"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 28
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Notifications.dnd ? "Do Not Disturb is enabled" : "All caught up — no notifications"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        TouchpadScrollBoost {
            id: scroll
            flickable: listView
            mouseStep: Keybinds.scroll.notifications.mouseStepPx
        }
    }
}
