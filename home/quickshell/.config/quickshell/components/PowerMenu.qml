pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import ".."

FocusScope {
    id: root

    property int selectedIndex: 0

    readonly property var actions: [
        { id: "lock", label: "Lock", icon: "󰌾", danger: false },
        { id: "logout", label: "Logout", icon: "󰍃", danger: false },
        { id: "hibernate", label: "Hibernate", icon: "󰤄", danger: false },
        { id: "reboot", label: "Reboot", icon: "󰜉", danger: false },
        { id: "poweroff", label: "Poweroff", icon: "󰐥", danger: true }
    ]

    function trigger(actionId: string): void {
        ShellState.closeOverlay();
        if (actionId === "lock")
            ShellState.lockScreen();
        else if (actionId === "logout")
            Quickshell.execDetached(Settings.logoutCommand);
        else if (actionId === "hibernate")
            Quickshell.execDetached(Settings.hibernateCommand);
        else if (actionId === "reboot")
            Quickshell.execDetached(Settings.rebootCommand);
        else if (actionId === "poweroff")
            Quickshell.execDetached(Settings.poweroffCommand);
    }

    Component.onCompleted: forceActiveFocus()

    Keys.onEscapePressed: ShellState.closeOverlay()
    Keys.onLeftPressed: selectedIndex = (selectedIndex - 1 + actions.length) % actions.length
    Keys.onRightPressed: selectedIndex = (selectedIndex + 1) % actions.length
    Keys.onReturnPressed: trigger(actions[selectedIndex].id)
    Keys.onEnterPressed: trigger(actions[selectedIndex].id)
    Keys.onSpacePressed: trigger(actions[selectedIndex].id)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Q && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            ShellState.closeOverlay();
            event.accepted = true;
            return;
        }
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
            const idx = event.key - Qt.Key_1;
            trigger(actions[idx].id);
            event.accepted = true;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: "Power"
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Settings.smallFontSize + 1
                font.weight: Font.DemiBold
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: "←/→ select · Enter · Esc"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.smallFontSize
            }
        }

        Row {
            width: parent.width
            height: parent.height - 28
            spacing: 8

            Repeater {
                model: root.actions

                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.selectedIndex
                    readonly property bool hovered: tileMouse.containsMouse

                    width: (parent.width - 32) / 5
                    height: parent.height
                    radius: 14
                    color: (selected || hovered)
                        ? (modelData.danger ? Theme.dangerSurface : Theme.chipActive)
                        : Theme.chipSurface
                    border.width: 1
                    border.color: (selected || hovered)
                        ? (modelData.danger ? Theme.dangerBorder : Theme.borderStrong)
                        : Theme.transparent
                    scale: tileMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color {
                        ColorAnimation { duration: Settings.fastAnimationDuration }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.icon
                            color: (tile.selected || tile.hovered)
                                ? (tile.modelData.danger ? Theme.critical : Theme.accent)
                                : Theme.foreground
                            font.family: Theme.iconFont
                            font.pixelSize: 24
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.label
                            color: (tile.selected || tile.hovered)
                                ? (tile.modelData.danger ? Theme.critical : Theme.foreground)
                                : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                            font.weight: tile.selected ? Font.DemiBold : Font.Medium
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = tile.index
                        onClicked: root.trigger(tile.modelData.id)
                    }
                }
            }
        }
    }
}
