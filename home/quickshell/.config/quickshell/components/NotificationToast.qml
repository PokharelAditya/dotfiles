pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Quickshell.Widgets
import ".."

// Sleek single-line 36px pill notification toast (never increases bar height or blocks window content!).
// Hover pauses auto-dismiss; Left-click opens full NotificationHistory list; Right-click or × dismisses.
Item {
    id: root

    property var item: Notifications.activeToast
    readonly property bool isCritical: !!item && item.urgency === NotificationUrgency.Critical
    readonly property string primaryText: {
        if (!item)
            return "";
        const sum = item.summary || item.appName || "Notification";
        const app = item.appName || "";
        if (app && sum.toLowerCase() !== app.toLowerCase())
            return sum;
        return sum;
    }
    readonly property string secondaryText: {
        if (!item)
            return "";
        if (item.body && item.body.length > 0)
            return "· " + item.body.replace(/\s+/g, " ");
        const app = item.appName || "";
        const sum = item.summary || "";
        if (app && sum.toLowerCase() !== app.toLowerCase())
            return "· " + app;
        return "";
    }
    readonly property var compactActions: (item?.actions ?? []).slice(0, 2)

    // Measure natural single-line width so pill hugs notification cleanly without huge gaps
    Text {
        id: measureSummary
        visible: false
        text: root.primaryText
        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: Settings.fontSize
        font.weight: Font.DemiBold
    }

    Text {
        id: measureBody
        visible: false
        text: root.secondaryText
        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: Settings.smallFontSize + 1
    }

    readonly property real actionsWidth: actionsRow.visible ? (actionsRow.implicitWidth + 6) : 0
    readonly property real desiredWidth: Math.max(
        240,
        Math.min(540, Math.ceil(measureSummary.implicitWidth + (root.secondaryText ? measureBody.implicitWidth + 6 : 0) + actionsWidth + 78))
    )

    implicitWidth: desiredWidth
    implicitHeight: Settings.barHeight

    HoverHandler {
        onHoveredChanged: Notifications.toastPaused = hovered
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
        id: contentRow
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 8
        spacing: 8

        // Compact 22x22 circular icon/avatar
        Rectangle {
            width: 22
            height: 22
            radius: 11
            anchors.verticalCenter: parent.verticalCenter
            color: root.isCritical ? Theme.dangerSurface : Theme.chipSurface
            border.width: 1
            border.color: root.isCritical ? Theme.dangerBorder : Theme.border

            IconImage {
                id: toastIcon
                anchors.centerIn: parent
                implicitSize: 15
                source: (root.visible && root.item?.iconSource) ? root.item.iconSource : ""
                visible: source.toString() !== "" && status !== Image.Error
            }

            Text {
                anchors.centerIn: parent
                visible: !toastIcon.visible
                text: root.isCritical ? "󰀪" : "󰂚"
                color: root.isCritical ? Theme.critical : Theme.accent
                font.family: Theme.iconFont
                font.pixelSize: 12
            }
        }

        // Single-line summary + body snippet (strictly fits inside 36px pill!)
        Item {
            width: Math.max(80, parent.width - 58 - (actionsRow.visible ? (actionsRow.implicitWidth + 8) : 0))
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter
            clip: true

            Row {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 6

                Text {
                    id: sumText
                    text: root.primaryText
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    width: root.secondaryText !== ""
                        ? Math.min(implicitWidth, Math.max(90, parent.width * 0.56))
                        : Math.min(implicitWidth, parent.width)
                    color: root.isCritical ? Theme.critical : Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: root.secondaryText !== "" && (parent.width - sumText.width - 6) > 28
                    width: Math.max(0, parent.width - sumText.width - 6)
                    text: root.secondaryText
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Optional compact inline action chip(s)
        Row {
            id: actionsRow
            visible: root.compactActions.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Repeater {
                model: root.compactActions

                Rectangle {
                    id: actChip
                    required property var modelData
                    height: 22
                    width: Math.min(82, actTxt.implicitWidth + 14)
                    radius: 11
                    color: actMouse.containsMouse ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: actMouse.containsMouse ? Theme.borderStrong : Theme.border

                    Text {
                        id: actTxt
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 68)
                        elide: Text.ElideRight
                        text: actChip.modelData.text || "Open"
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
                        onClicked: event => {
                            event.accepted = true;
                            if (root.item)
                                Notifications.invokeAction(root.item.uid, actChip.modelData.idx);
                        }
                    }
                }
            }
        }

        // Compact dismiss button
        Rectangle {
            width: 22
            height: 22
            radius: 11
            anchors.verticalCenter: parent.verticalCenter
            color: closeMouse.containsMouse ? Theme.hover : Theme.transparent

            Text {
                anchors.centerIn: parent
                text: "󰅖"
                color: closeMouse.containsMouse ? Theme.foreground : Theme.subtle
                font.family: Theme.iconFont
                font.pixelSize: 12
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    event.accepted = true;
                    Notifications.dismissToast();
                }
            }
        }
    }
}
