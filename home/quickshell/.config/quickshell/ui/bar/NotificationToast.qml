pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "../.."
import "../panels"

// Sleek single-line 36px pill notification toast (never increases bar height or blocks window content!).
// Hover pauses auto-dismiss; Left-click opens NotificationHistory; Right-click or × dismisses & marks as read.
// Smoothly animates when a new notification replaces an already-visible toast!
Item {
    id: root

    property var incoming: Notifications.activeToast
    property var item: null
    property real swapSlideY: 0
    property real swapOpacity: 1

    readonly property bool isCritical: !!item && item.urgency === NotificationUrgency.Critical
    readonly property string primaryText: {
        if (!item)
            return "";
        return item.summary || item.appName || "Notification";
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

    // Keep the outgoing row intact until it fades out. During a burst, take the
    // latest pending entry at the swap point instead of restarting every frame.
    onIncomingChanged: {
        if (!visible || !item || !incoming) {
            resetRow();
        } else if (incoming !== item && !slideOut.running) {
            slideIn.stop();
            slideOut.start();
        }
    }

    function resetRow(): void {
        slideOut.stop();
        slideIn.stop();
        item = incoming;
        swapSlideY = 0;
        swapOpacity = 1;
    }

    onVisibleChanged: resetRow()

    ParallelAnimation {
        id: slideOut
        NumberAnimation { target: root; property: "swapSlideY"; to: -9; duration: 115; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "swapOpacity"; to: 0; duration: 115; easing.type: Easing.InOutQuad }
        onFinished: {
            root.item = root.incoming;
            slideIn.start();
        }
    }

    ParallelAnimation {
        id: slideIn
        NumberAnimation { target: root; property: "swapSlideY"; from: 11; to: 0; duration: 280; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "swapOpacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutQuad }
    }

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

    readonly property real actionsWidth: actionsRow.visible ? (actionsRow.implicitWidth + 14) : 0
    readonly property real desiredWidth: Math.max(
        240,
        Math.min(540, Math.ceil(measureSummary.implicitWidth + (root.secondaryText ? measureBody.implicitWidth + 6 : 0) + actionsWidth + 86))
    )

    implicitWidth: desiredWidth
    implicitHeight: Settings.barHeight
    clip: true

    HoverHandler {
        onHoveredChanged: Notifications.toastPaused = hovered
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            const gesture = event.button === Qt.RightButton ? "right" : event.button === Qt.MiddleButton ? "middle" : "left";
            const action = Keybinds.barAction("toast", gesture);
            if (action === "dismissToast")
                Notifications.dismissToast(true);
            else if (action === "openNotifications")
                ShellState.openNotifications();
            else if (action === "openMedia")
                ShellState.openMedia();
        }
    }

    Row {
        id: contentRow
        enabled: !slideOut.running
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 9
        anchors.rightMargin: 8
        y: root.swapSlideY
        height: parent.height
        opacity: root.swapOpacity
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
            width: Math.max(80, parent.width - 60 - (actionsRow.visible ? (actionsRow.implicitWidth + 8) : 0))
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

        // Compact dismiss button (marks read!)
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
                    Notifications.dismissToast(true);
                }
            }
        }
    }
}
