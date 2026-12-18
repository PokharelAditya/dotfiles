pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."

Flickable {
    id: root

    property real maxWidth: Settings.trayMaxWidth
    readonly property int count: trayItems.count

    function iconSource(icon: string): string {
        if (!icon)
            return "";
        if (icon.includes("?path=")) {
            const parts = icon.split("?path=");
            const name = parts[0].slice(parts[0].lastIndexOf("/") + 1);
            const themed = Quickshell.iconPath(name, true);
            return themed || Qt.resolvedUrl(parts[1] + "/" + name);
        }
        if (icon.startsWith("/") || icon.startsWith("file:") || icon.startsWith("qrc:") || icon.startsWith("data:"))
            return icon;
        return Quickshell.iconPath(icon, true) || icon;
    }

    implicitWidth: Math.min(maxWidth, row.implicitWidth)
    implicitHeight: Settings.workspaceHeight
    contentWidth: row.implicitWidth
    contentHeight: height
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentWidth > width
    clip: true

    TrayMenu { id: menu }

    Row {
        id: row
        spacing: 2

        Repeater {
            id: trayItems
            // Like Caelestia, omit passive items; ScriptModel retains delegates
            // while statuses change instead of rebuilding the entire tray.
            model: ScriptModel {
                values: SystemTray.items.values.filter(i => i.status !== Status.Passive)
            }

            BarButton {
                id: button
                required property SystemTrayItem modelData
                implicitWidth: Settings.trayButtonSize
                implicitHeight: Settings.workspaceHeight
                tooltip: (modelData.tooltipTitle || modelData.title || modelData.id) + (modelData.tooltipDescription ? "\n" + modelData.tooltipDescription.replace(/<[^>]*>/g, "") : "")
                scrollable: true
                onScrolled: steps => modelData.scroll(steps * 120, false)
                onClicked: mouseButton => {
                    if ((mouseButton === Qt.RightButton || modelData.onlyMenu) && modelData.hasMenu)
                        menu.openFor(modelData.menu, button, modelData.title || modelData.id);
                    else if (mouseButton === Qt.MiddleButton)
                        modelData.secondaryActivate();
                    else if (mouseButton === Qt.LeftButton)
                        modelData.activate();
                }

                IconImage {
                    id: image
                    anchors.centerIn: parent
                    implicitSize: Settings.trayIconSize
                    source: root.iconSource(button.modelData.icon)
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
                    visible: button.modelData.status === Status.NeedsAttention
                    color: Theme.warning
                }
            }
        }
    }
}
