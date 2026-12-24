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

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: Theme.transparent
                        border.width: 1
                        border.color: tile.highlighted ? tile.tone : Theme.border
                        opacity: tile.highlighted ? 0.55 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.icon
                            color: tile.highlighted ? tile.tone : Theme.foreground
                            font.family: Theme.iconFont
                            font.pixelSize: 24
                            scale: tile.highlighted ? 1.10 : 1.0
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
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
