pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import "../.."

PopupWindow {
    id: root

    property var rootHandle: null
    property var menuStack: []
    property var headings: []
    property int selectedIndex: -1
    property Item anchorTarget: null

    readonly property bool inSubmenu: menuStack.length > 1
    readonly property var currentSubHandle: inSubmenu ? menuStack[menuStack.length - 1] : null
    readonly property var activeChildren: inSubmenu ? subOpener.children : rootOpener.children

    function openFor(menu: QsMenuHandle, target: Item, title: string): void {
        // Clicking the same tray icon again toggles the menu closed
        if (visible && anchorTarget === target) {
            visible = false;
            return;
        }
        anchorTarget = target;
        anchor.item = target;
        rootHandle = menu;
        menuStack = [menu];
        headings = [title];
        selectedIndex = -1;
        list.contentY = 0;
        visible = true;
    }

    function back(): void {
        if (menuStack.length > 1) {
            menuStack = menuStack.slice(0, -1);
            headings = headings.slice(0, -1);
            selectedIndex = -1;
            list.contentY = 0;
        }
    }

    function trigger(entry: QsMenuEntry): void {
        if (!entry || !entry.enabled || entry.isSeparator)
            return;
        if (entry.hasChildren) {
            menuStack = menuStack.concat([entry]);
            headings = headings.concat([entry.text.replace(/&/g, "")]);
            selectedIndex = -1;
            list.contentY = 0;
        } else {
            entry.triggered();
            visible = false;
        }
    }

    function moveSelection(direction: int): void {
        const entries = activeChildren.values;
        if (!entries || !entries.length)
            return;
        for (let i = 1; i <= entries.length; i++) {
            const next = (selectedIndex + direction * i + entries.length) % entries.length;
            if (!entries[next].isSeparator && entries[next].enabled) {
                selectedIndex = next;
                const item = items.itemAt(next);
                if (item && item.y < list.contentY)
                    list.contentY = item.y;
                else if (item && item.y + item.height > list.contentY + list.height)
                    list.contentY = item.y + item.height - list.height;
                return;
            }
        }
    }

    visible: false
    grabFocus: true
    color: Theme.transparent
    implicitWidth: 280
    implicitHeight: Math.min(500, Math.max(76, content.implicitHeight + 16))
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    onVisibleChanged: {
        if (!visible) {
            menuStack = [];
            headings = [];
            rootHandle = null;
            anchorTarget = null;
            selectedIndex = -1;
        }
    }

    // Keep root DBusMenuHandle referenced for the entire lifetime of the popup!
    // Dropping this ref destroys the underlying DBusMenu and all submenu entries.
    QsMenuOpener {
        id: rootOpener
        menu: root.visible ? root.rootHandle : null
    }

    // Secondary opener for active submenu levels; calling ref() emits DBus
    // "opened" so lazy submenus (e.g. nm-applet, blueman) populate their children.
    QsMenuOpener {
        id: subOpener
        menu: root.visible ? root.currentSubHandle : null
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.popup
        border.width: 1
        border.color: Theme.popupBorder
        focus: true
        opacity: root.visible ? 1 : 0
        scale: root.visible ? 1 : 0.95
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuart }
        }

        Keys.onPressed: event => {
            if (Keybinds.matches("tray", "up", event)) {
                root.moveSelection(-1);
                event.accepted = true;
            } else if (Keybinds.matches("tray", "down", event)) {
                root.moveSelection(1);
                event.accepted = true;
            } else if (Keybinds.matches("tray", "activate", event)) {
                root.trigger(root.activeChildren.values[root.selectedIndex]);
                event.accepted = true;
            } else if (Keybinds.matches("tray", "submenu", event)) {
                const entry = root.activeChildren.values[root.selectedIndex];
                if (entry?.hasChildren)
                    root.trigger(entry);
                event.accepted = true;
            } else if (Keybinds.matches("tray", "back", event)) {
                root.back();
                event.accepted = true;
            } else if (Keybinds.isClose("tray", event)) {
                root.visible = false;
                event.accepted = true;
            }
        }

        Flickable {
            id: list
            anchors.fill: parent
            anchors.margins: 8
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: content
                width: list.width
                spacing: 2

                // Header (acts as Back button when inside a submenu)
                Rectangle {
                    width: content.width
                    height: 30
                    radius: 9
                    color: root.inSubmenu && headerMouse.containsMouse ? Theme.hover : Theme.transparent

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        Text {
                            visible: root.inSubmenu
                            text: "󰅁"
                            color: Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: parent.width - (root.inSubmenu ? 24 : 0)
                            text: root.headings[root.headings.length - 1] || "Menu"
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: headerMouse
                        anchors.fill: parent
                        enabled: root.inSubmenu
                        hoverEnabled: true
                        cursorShape: root.inSubmenu ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.back()
                    }
                }

                Rectangle {
                    width: content.width - 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 1
                    color: Theme.separator
                }

                Repeater {
                    id: items
                    model: root.activeChildren

                    Rectangle {
                        id: entryItem
                        required property QsMenuEntry modelData
                        required property int index
                        width: content.width
                        height: modelData.isSeparator ? 9 : 32
                        radius: 8
                        color: index === root.selectedIndex && !modelData.isSeparator ? Theme.hover : Theme.transparent
                        opacity: modelData.enabled || modelData.isSeparator ? 1 : Theme.disabledOpacity

                        Rectangle {
                            visible: entryItem.modelData.isSeparator
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: Theme.separator
                        }

                        Text {
                            visible: !entryItem.modelData.isSeparator && entryItem.modelData.buttonType !== QsMenuButtonType.None
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: entryItem.modelData.checkState === Qt.Checked ? (entryItem.modelData.buttonType === QsMenuButtonType.RadioButton ? "●" : "✓") : entryItem.modelData.checkState === Qt.PartiallyChecked ? "−" : ""
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize
                        }

                        IconImage {
                            visible: !entryItem.modelData.isSeparator && entryItem.modelData.buttonType === QsMenuButtonType.None && entryItem.modelData.icon !== ""
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 16
                            source: entryItem.modelData.icon
                        }

                        Text {
                            visible: !entryItem.modelData.isSeparator
                            x: 32
                            width: parent.width - 54
                            anchors.verticalCenter: parent.verticalCenter
                            text: entryItem.modelData.text.replace(/&/g, "")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize
                        }

                        Text {
                            visible: entryItem.modelData.hasChildren && !entryItem.modelData.isSeparator
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰅂"
                            color: Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: entryItem.modelData.enabled && !entryItem.modelData.isSeparator
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = entryItem.index
                            onClicked: root.trigger(entryItem.modelData)
                        }
                    }
                }

                // Fallback when submenu has no entries yet
                Text {
                    visible: items.count === 0
                    width: content.width
                    height: 30
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "No options"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize + 1
                }
            }
        }
    }
}
