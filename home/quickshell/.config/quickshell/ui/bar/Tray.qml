pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../.."
import "../widgets"

Row {
    id: root

    readonly property int count: trayItems.count
    spacing: 2
    height: Settings.workspaceHeight + 4

    function closeMenu(): void {
        menu.visible = false;
    }

    function iconSource(icon: string): string {
        if (!icon)
            return "";
        if (icon.includes("?path=")) {
            const parts = icon.split("?path=");
            const name = parts[0].slice(parts[0].lastIndexOf("/") + 1);
            const themed = Quickshell.iconPath(name, true);
            return themed || Qt.resolvedUrl(parts[1] + "/" + name);
        }
        if (icon.startsWith("/") || icon.startsWith("file:") || icon.startsWith("qrc:") || icon.startsWith("data:") || icon.startsWith("image:"))
            return icon;
        return Quickshell.iconPath(icon, true) || icon;
    }

    TrayMenu {
        id: menu
        onVisibleChanged: ShellState.trayMenuOpen = visible
    }

    Repeater {
        id: trayItems
        model: ScriptModel {
            values: SystemTray.items.values.filter(i => i && i.status !== Status.Passive)
        }

        BarButton {
            id: button
            required property SystemTrayItem modelData
            implicitWidth: Settings.trayButtonSize
            implicitHeight: Settings.workspaceHeight + 4
            horizontalPadding: 0
            tooltip: {
                if (!modelData)
                    return "";
                const title = modelData.tooltipTitle || modelData.title || modelData.id || "";
                const desc = modelData.tooltipDescription ? modelData.tooltipDescription.replace(/<[^>]*>/g, "") : "";
                return desc ? (title + "\n" + desc) : title;
            }
            scrollable: true
            onScrolled: steps => {
                if (!modelData)
                    return;
                const action = Keybinds.barAction("tray", steps > 0 ? "wheelUp" : "wheelDown");
                if (action === "scrollUp")
                    modelData.scroll(Math.abs(steps) * 120, false);
                else if (action === "scrollDown")
                    modelData.scroll(-Math.abs(steps) * 120, false);
            }
            onClicked: mouseButton => {
                if (!modelData)
                    return;
                const gesture = mouseButton === Qt.RightButton ? "right" : mouseButton === Qt.MiddleButton ? "middle" : "left";
                const action = Keybinds.barAction("tray", gesture);
                if (action === "openMenu") {
                    if (modelData.hasMenu)
                        menu.openFor(modelData.menu, button, modelData.title || modelData.id);
                } else if (action === "activate") {
                    if (modelData.hasMenu && modelData.onlyMenu)
                        menu.openFor(modelData.menu, button, modelData.title || modelData.id);
                    else
                        modelData.activate();
                } else if (action === "secondaryActivate") {
                    modelData.secondaryActivate();
                } else if (action === "scrollUp") {
                    modelData.scroll(120, false);
                } else if (action === "scrollDown") {
                    modelData.scroll(-120, false);
                }
            }

            IconImage {
                id: image
                anchors.centerIn: parent
                implicitSize: Settings.trayIconSize
                source: button.modelData ? root.iconSource(button.modelData.icon) : ""
            }

            Text {
                anchors.centerIn: parent
                visible: image.status === Image.Error || image.source.toString() === ""
                text: "󰀻"
                color: Theme.muted
                font.family: Theme.iconFont
                font.pixelSize: Settings.iconSize
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 3
                width: 4
                height: 4
                radius: 2
                visible: !!button.modelData && button.modelData.status === Status.NeedsAttention
                color: Theme.warning
            }
        }
    }
}
