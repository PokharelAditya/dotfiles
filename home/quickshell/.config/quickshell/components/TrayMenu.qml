pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import ".."

PopupWindow {
    id: root

    property var menuStack: []
    property var headings: []
    property int selectedIndex: -1

    function openFor(menu: QsMenuHandle, target: Item, title: string): void {
        anchor.item = target;
        menuStack = [menu];
        headings = [title];
        selectedIndex = -1;
        visible = true;
    }

    function back(): void {
        if (menuStack.length > 1) {
            menuStack = menuStack.slice(0, -1);
            headings = headings.slice(0, -1);
            selectedIndex = -1;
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
        const entries = opener.children.values;
        if (!entries.length)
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
    implicitHeight: Math.min(500, content.implicitHeight + 16)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    onVisibleChanged: {
        if (!visible) {
            menuStack = [];
            headings = [];
        }
    }

    QsMenuOpener {
        id: opener
        menu: root.visible && root.menuStack.length ? root.menuStack[root.menuStack.length - 1] : null
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.popup
        border.width: 1
        border.color: Theme.popupBorder
        focus: true

        Keys.onEscapePressed: root.visible = false
        Keys.onLeftPressed: root.back()
        Keys.onUpPressed: root.moveSelection(-1)
        Keys.onDownPressed: root.moveSelection(1)
        Keys.onReturnPressed: root.trigger(opener.children.values[root.selectedIndex])
        Keys.onRightPressed: {
            const entry = opener.children.values[root.selectedIndex];
            if (entry?.hasChildren)
                root.trigger(entry);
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

                BarButton {
                    width: content.width
                    text: (root.menuStack.length > 1 ? "‹  " : "") + (root.headings[root.headings.length - 1] || "Menu")
                    foreground: Theme.accent
                    onClicked: root.back()
                }

                Repeater {
                    id: items
                    model: opener.children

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
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "›"
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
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
            }
        }
    }
}
