pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Quickshell.Widgets
import ".."

Item {
    id: root

    readonly property var item: Notifications.activeToast
    readonly property bool isCritical: item && item.urgency === NotificationUrgency.Critical

    implicitHeight: Math.max(76, contentCol.implicitHeight + 24)

    HoverHandler {
        onHoveredChanged: Notifications.toastPaused = hovered
    }

    // Left urgency stripe
    Rectangle {
        visible: root.isCritical
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 10
        width: 3
        radius: 2
        color: Theme.critical
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                Notifications.dismissToast();
            else
                ShellState.openNotifications();
        }
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: root.isCritical ? 20 : 14
        anchors.rightMargin: 12
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 12

        // Icon / Image
        Rectangle {
            width: 40
            height: 40
            radius: 12
            color: Theme.chipSurface
            anchors.top: parent.top

            IconImage {
                id: toastIcon
                anchors.centerIn: parent
                implicitSize: 28
                source: root.item?.iconSource || ""
                visible: source.toString() !== "" && status !== Image.Error
            }

            Text {
                anchors.centerIn: parent
                visible: !toastIcon.visible
                text: root.isCritical ? "󰀪" : "󰂚"
                color: root.isCritical ? Theme.critical : Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 20
            }
        }

        Column {
            id: contentCol
            width: parent.width - 86
            spacing: 3

            Row {
                width: parent.width
                spacing: 6

                Text {
                    text: root.item?.appName || "Notification"
                    textFormat: Text.PlainText
                    color: root.isCritical ? Theme.critical : Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    text: "· now"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize
                }
            }

            Text {
                width: parent.width
                text: root.item?.summary || ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize + 1
                font.weight: Font.DemiBold
            }

            Text {
                visible: text.length > 0
                width: parent.width
                text: root.item?.body || ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize - 1
            }

            // Notification actions
            Flow {
                visible: (root.item?.actions?.length ?? 0) > 0
                width: parent.width
                spacing: 6
                topPadding: 4

                Repeater {
                    model: root.item?.actions ?? []

                    Rectangle {
                        id: actBtn
                        required property var modelData
                        height: 24
                        width: actLbl.implicitWidth + 16
                        radius: 8
                        color: actMouse.containsMouse ? Theme.chipActive : Theme.chipSurface

                        Text {
                            id: actLbl
                            anchors.centerIn: parent
                            text: actBtn.modelData.text || "Open"
                            textFormat: Text.PlainText
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: actMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Notifications.invokeAction(root.item, actBtn.modelData)
                        }
                    }
                }
            }
        }

        // Dismiss button
        BarButton {
            anchors.top: parent.top
            icon: "󰅖"
            iconColor: Theme.subtle
            horizontalPadding: 4
            onClicked: Notifications.dismissToast()
        }
    }
}
