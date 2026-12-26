pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../.."
import "../widgets"

FocusScope {
    id: root

    readonly property var actions: [
        { id: "lock", label: "Lock", icon: "󰌾", danger: false },
        { id: "exit", label: "Exit", icon: "󰍃", danger: false },
        { id: "hibernate", label: "Hibernate", icon: "󰤄", danger: false },
        { id: "reboot", label: "Reboot", icon: "󰜉", danger: false },
        { id: "shutdown", label: "Shutdown", icon: "󰐥", danger: true }
    ]

    function trigger(actionId: string): void {
        ShellState.closeOverlay();
        if (actionId === "lock")
            ShellState.lockScreen();
        else if (actionId === "exit")
            Quickshell.execDetached(Settings.logoutCommand);
        else if (actionId === "hibernate")
            Quickshell.execDetached(Settings.hibernateCommand);
        else if (actionId === "reboot")
            Quickshell.execDetached(Settings.rebootCommand);
        else if (actionId === "shutdown")
            Quickshell.execDetached(Settings.poweroffCommand);
    }

    function keyHintFor(actionId: string): string {
        const val = Keybinds.panels?.power?.[actionId];
        if (!val)
            return "";
        const first = Array.isArray(val) ? val[0] : val;
        if (typeof first !== "string" || first.trim() === "" || first.toLowerCase() === "none")
            return "";
        return first.length <= 2 ? first.toUpperCase() : "";
    }

    Component.onCompleted: forceActiveFocus()

    Keys.onPressed: event => {
        if (Keybinds.isClose("power", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
            return;
        }
        for (let i = 0; i < actions.length; i++) {
            if (Keybinds.matches("power", actions[i].id, event)) {
                if (!event.isAutoRepeat)
                    buttons.itemAt(i).begin(event.key);
                event.accepted = true;
                return;
            }
        }
    }

    Keys.onReleased: event => {
        for (let i = 0; i < buttons.count; i++)
            buttons.itemAt(i).releaseKey(event);
    }

    Row {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Repeater {
            id: buttons
            model: root.actions

            HoldButton {
                id: tile
                required property var modelData
                readonly property string keyHint: root.keyHintFor(modelData.id)
                panel: root
                danger: modelData.danger
                enabled: ShellState.mode === "power" && !ShellState.locked
                width: (parent.width - (buttons.count - 1) * parent.spacing) / buttons.count
                height: parent.height
                onConfirmed: root.trigger(modelData.id)
                onHoldingChanged: {
                    if (holding) {
                        for (let i = 0; i < buttons.count; ++i) {
                            const other = buttons.itemAt(i);
                            if (other !== tile && other.holding)
                                other.cancel();
                        }
                    }
                }

                // Subtle live keycap badge showing the hold-shortcut key
                Rectangle {
                    visible: tile.keyHint !== ""
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 6
                    anchors.rightMargin: 6
                    width: 17
                    height: 17
                    radius: 5
                    color: tile.highlighted ? Qt.alpha(tile.tone, 0.22) : Qt.alpha(Theme.foreground, 0.06)
                    border.width: 1
                    border.color: tile.highlighted ? Qt.alpha(tile.tone, 0.45) : Theme.transparent

                    Text {
                        anchors.centerIn: parent
                        text: tile.keyHint
                        color: tile.highlighted ? tile.tone : Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 36
                        height: 36
                        radius: 12
                        color: Qt.alpha(
                            tile.tone,
                            tile.highlighted ? 0.22 : (tile.danger ? 0.12 : 0.08)
                        )
                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                        Text {
                            anchors.centerIn: parent
                            text: tile.modelData.icon
                            color: tile.highlighted || tile.danger ? tile.tone : Theme.foreground
                            font.family: Theme.iconFont
                            font.pixelSize: 20
                            scale: tile.highlighted ? 1.10 : 1.0
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.modelData.label
                        color: tile.highlighted ? Theme.foreground : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: tile.highlighted ? Font.DemiBold : Font.Medium
                    }
                }
            }
        }
    }
}
