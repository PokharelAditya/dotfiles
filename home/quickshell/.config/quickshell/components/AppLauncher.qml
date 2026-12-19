pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import ".."

FocusScope {
    id: root

    property string query: ""
    property int currentIndex: 0
    property int openRevision: ShellState.launcherOpenRevision

    function resetAndFocus(): void {
        query = "";
        currentIndex = 0;
        listView.positionViewAtBeginning();
        searchInput.forceActiveFocus();
    }

    onOpenRevisionChanged: Qt.callLater(resetAndFocus)
    Component.onCompleted: Qt.callLater(resetAndFocus)

    Connections {
        target: ShellState
        function onLauncherTabChanged(): void {
            root.currentIndex = 0;
            listView.positionViewAtBeginning();
            searchInput.forceActiveFocus();
        }
    }

    function isKittyToplevel(t: HyprlandToplevel): bool {
        const cls = (t.wayland?.appId || t.lastIpcObject?.class || t.lastIpcObject?.initialClass || "").toLowerCase();
        return cls === "kitty" || cls.includes("kitty");
    }

    function toplevelClass(t: HyprlandToplevel): string {
        return t.wayland?.appId || t.lastIpcObject?.class || t.lastIpcObject?.initialClass || "Window";
    }

    function toplevelTitle(t: HyprlandToplevel): string {
        return t.title || t.wayland?.title || t.lastIpcObject?.title || toplevelClass(t);
    }

    function iconForApp(iconName: string): string {
        if (!iconName)
            return "";
        if (iconName.startsWith("/") || iconName.startsWith("file:") || iconName.startsWith("image:"))
            return iconName;
        return Quickshell.iconPath(iconName, true) || "";
    }

    function iconForClass(appClass: string): string {
        if (!appClass)
            return "";
        const entry = DesktopEntries.heuristicLookup(appClass);
        if (entry?.icon) {
            const resolved = iconForApp(entry.icon);
            if (resolved)
                return resolved;
        }
        return Quickshell.iconPath(appClass.toLowerCase(), true) || "";
    }

    readonly property var allDesktopApps: {
        const list = DesktopEntries.applications.values.filter(a => a && !a.noDisplay);
        return list.slice().sort((a, b) => (a.name || "").localeCompare(b.name || ""));
    }

    readonly property var kittyWindows: Hyprland.toplevels.values.filter(t => t && isKittyToplevel(t))
    readonly property var otherWindows: Hyprland.toplevels.values.filter(t => t && !isKittyToplevel(t))

    function scoreMatch(needle: string, primary: string, secondary: string): int {
        if (!needle)
            return 1;
        const p = (primary || "").toLowerCase();
        const s = (secondary || "").toLowerCase();
        if (p === needle)
            return 100;
        if (p.startsWith(needle))
            return 80;
        if (p.includes(" " + needle))
            return 60;
        if (p.includes(needle))
            return 45;
        if (s.includes(needle))
            return 25;
        return 0;
    }

    readonly property var filteredItems: {
        const q = query.trim().toLowerCase();
        const tab = ShellState.launcherTab;

        if (tab === "apps") {
            const scored = [];
            for (const app of allDesktopApps) {
                const extra = [app.genericName || "", app.comment || "", app.id || "", (app.keywords || []).join(" ")].join(" ");
                const sc = scoreMatch(q, app.name || "", extra);
                if (sc > 0) {
                    scored.push({
                        kind: "app",
                        score: sc,
                        title: app.name || app.id,
                        subtitle: app.genericName || app.comment || "",
                        icon: iconForApp(app.icon),
                        badge: "",
                        monitor: "",
                        app: app,
                        toplevel: null
                    });
                }
            }
            if (q.length > 0)
                scored.sort((a, b) => b.score - a.score || a.title.localeCompare(b.title));
            return scored;
        }

        const source = tab === "terminals" ? kittyWindows : otherWindows;
        const results = [];
        for (const t of source) {
            const cls = toplevelClass(t);
            const title = toplevelTitle(t);
            const wsName = t.workspace?.name || "";
            const monName = t.monitor?.name || "";
            const sc = scoreMatch(q, title, cls + " " + wsName + " " + monName);
            if (sc > 0) {
                results.push({
                    kind: "window",
                    score: sc,
                    title: title,
                    subtitle: cls,
                    icon: iconForClass(cls),
                    badge: wsName.startsWith("special:") ? wsName.slice(8) : (wsName ? "WS " + wsName : ""),
                    monitor: monName,
                    app: null,
                    toplevel: t
                });
            }
        }
        if (q.length > 0)
            results.sort((a, b) => b.score - a.score || a.title.localeCompare(b.title));
        return results;
    }

    onFilteredItemsChanged: {
        if (currentIndex >= filteredItems.length)
            currentIndex = Math.max(0, filteredItems.length - 1);
    }

    function cycleTab(direction: int): void {
        const tabs = ["apps", "terminals", "windows"];
        const idx = tabs.indexOf(ShellState.launcherTab);
        ShellState.launcherTab = tabs[(idx + direction + tabs.length) % tabs.length];
    }

    function launchItem(item: var): void {
        if (!item)
            return;
        if (item.kind === "app" && item.app) {
            const app = item.app;
            ShellState.closeOverlay();
            if (app.runInTerminal && app.command && app.command.length > 0) {
                Quickshell.execDetached(Settings.terminalCommand.concat(["-e"]).concat(app.command));
            } else {
                app.execute();
            }
            return;
        }
        if (item.kind === "window" && item.toplevel) {
            const t = item.toplevel;
            const ws = t.workspace;
            ShellState.closeOverlay();
            if (ws && ws.name.startsWith("special:")) {
                const mon = t.monitor?.name || "";
                const shortName = ws.name.slice(8);
                if (mon && Hyprland.usingLua)
                    Hyprland.dispatch("hl.dsp.focus({ monitor = " + JSON.stringify(mon) + " })");
                if (t.monitor?.lastIpcObject?.specialWorkspace?.name !== ws.name) {
                    if (Hyprland.usingLua)
                        Hyprland.dispatch("hl.dsp.workspace.toggle_special(" + JSON.stringify(shortName) + ")");
                    else
                        Hyprland.dispatch("togglespecialworkspace " + shortName);
                }
            }
            if (t.wayland) {
                t.wayland.activate();
            } else if (t.address) {
                const addr = t.address.startsWith("0x") ? t.address : ("0x" + t.address);
                if (Hyprland.usingLua)
                    Hyprland.dispatch("hl.dsp.focus({ window = " + JSON.stringify("address:" + addr) + " })");
                else
                    Hyprland.dispatch("focuswindow address:" + addr);
            }
        }
    }

    function closeWindow(item: var): void {
        if (item?.toplevel?.wayland)
            item.toplevel.wayland.close();
    }

    Keys.onEscapePressed: ShellState.closeOverlay()
    Keys.onUpPressed: {
        if (filteredItems.length > 0) {
            currentIndex = (currentIndex - 1 + filteredItems.length) % filteredItems.length;
            listView.positionViewAtIndex(currentIndex, ListView.Contain);
        }
    }
    Keys.onDownPressed: {
        if (filteredItems.length > 0) {
            currentIndex = (currentIndex + 1) % filteredItems.length;
            listView.positionViewAtIndex(currentIndex, ListView.Contain);
        }
    }
    Keys.onTabPressed: event => {
        cycleTab(1);
        event.accepted = true;
    }
    Keys.onBacktabPressed: event => {
        cycleTab(-1);
        event.accepted = true;
    }
    Keys.onReturnPressed: launchItem(filteredItems[currentIndex])
    Keys.onEnterPressed: launchItem(filteredItems[currentIndex])

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // Search Bar on top
        Rectangle {
            width: parent.width
            height: 44
            radius: 14
            color: Theme.inputSurface
            border.width: 1
            border.color: searchInput.activeFocus ? Theme.borderStrong : Theme.border

            Row {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 10

                Text {
                    text: "󰍉"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }

                Item {
                    width: parent.width - 62
                    height: parent.height

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text.length === 0
                        text: ShellState.launcherTab === "apps"
                            ? "Search applications..."
                            : ShellState.launcherTab === "terminals"
                                ? "Search open kitty terminals..."
                                : "Search open apps..."
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize + 1
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.foreground
                        selectionColor: Theme.chipActive
                        selectedTextColor: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize + 1
                        clip: true
                        text: root.query
                        onTextChanged: {
                            root.query = text;
                            root.currentIndex = 0;
                        }
                    }
                }

                BarButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.query.length > 0
                    icon: "󰅖"
                    iconColor: Theme.subtle
                    horizontalPadding: 4
                    onClicked: {
                        root.query = "";
                        searchInput.forceActiveFocus();
                    }
                }
            }
        }

        // 3 Segmented Tabs: All Apps, Open Terminals (Kitty), Open Apps
        Row {
            width: parent.width
            spacing: 6

            Repeater {
                model: [
                    { id: "apps", icon: "󰀻", label: "All Apps", count: root.allDesktopApps.length },
                    { id: "terminals", icon: "󰆍", label: "Kitties", count: root.kittyWindows.length },
                    { id: "windows", icon: "󰖯", label: "Open Apps", count: root.otherWindows.length }
                ]

                Rectangle {
                    id: tabBtn
                    required property var modelData
                    readonly property bool active: ShellState.launcherTab === modelData.id

                    width: (parent.width - 12) / 3
                    height: 32
                    radius: 10
                    color: active ? Theme.chipActive : tabMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: active ? Theme.borderStrong : Theme.transparent

                    Behavior on color {
                        ColorAnimation { duration: Settings.fastAnimationDuration }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: tabBtn.modelData.icon
                            color: tabBtn.active ? Theme.accent : Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 14
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: tabBtn.modelData.label
                            color: tabBtn.active ? Theme.foreground : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize
                            font.weight: tabBtn.active ? Font.DemiBold : Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 18
                            width: Math.max(20, countLbl.implicitWidth + 10)
                            radius: 9
                            color: tabBtn.active ? Theme.accent : Theme.inputSurface
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: countLbl
                                anchors.centerIn: parent
                                text: tabBtn.modelData.count
                                color: tabBtn.active ? Theme.accentText : Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.launcherTab = tabBtn.modelData.id
                    }
                }
            }
        }

        // Results List
        Item {
            width: parent.width
            height: parent.height - 96

            ListView {
                id: listView
                anchors.fill: parent
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: root.filteredItems
                currentIndex: root.currentIndex

                delegate: Rectangle {
                    id: rowItem
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.currentIndex

                    width: listView.width
                    height: 46
                    radius: 12
                    color: selected ? Theme.chipActive : rowMouse.containsMouse ? Theme.hover : Theme.transparent
                    border.width: 1
                    border.color: selected ? Theme.border : Theme.transparent

                    Behavior on color {
                        ColorAnimation { duration: 100 }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        // App / Window Icon
                        Item {
                            width: 28
                            height: 28
                            anchors.verticalCenter: parent.verticalCenter

                            IconImage {
                                id: itemIcon
                                anchors.fill: parent
                                implicitSize: 28
                                source: rowItem.modelData.icon
                                visible: rowItem.modelData.icon !== "" && status !== Image.Error
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !itemIcon.visible
                                text: rowItem.modelData.kind === "window" ? "󰆍" : "󰀻"
                                color: Theme.accent
                                font.family: Theme.iconFont
                                font.pixelSize: 20
                            }
                        }

                        // Title & Subtitle
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (rowItem.modelData.kind === "window" ? 175 : 54)
                            spacing: 1

                            Text {
                                width: parent.width
                                text: rowItem.modelData.title
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: rowItem.selected ? Font.DemiBold : Font.Medium
                            }

                            Text {
                                visible: rowItem.modelData.subtitle !== ""
                                width: parent.width
                                text: rowItem.modelData.subtitle
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize
                            }
                        }

                        // Workspace / Monitor pills + close button for open windows
                        Row {
                            visible: rowItem.modelData.kind === "window"
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                visible: rowItem.modelData.badge !== ""
                                height: 22
                                width: Math.min(72, wsBadgeTxt.implicitWidth + 14)
                                radius: 11
                                color: Theme.chipSurface
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    id: wsBadgeTxt
                                    anchors.centerIn: parent
                                    text: rowItem.modelData.badge
                                    textFormat: Text.PlainText
                                    color: Theme.accent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Settings.smallFontSize
                                    font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 12
                                color: closeWinMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                                anchors.verticalCenter: parent.verticalCenter
                                z: 2

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    color: closeWinMouse.containsMouse ? Theme.critical : Theme.subtle
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: closeWinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: event => {
                                        event.accepted = true;
                                        root.closeWindow(rowItem.modelData);
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        anchors.rightMargin: rowItem.modelData.kind === "window" ? 36 : 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.currentIndex = rowItem.index
                        onClicked: root.launchItem(rowItem.modelData)
                    }
                }
            }

            // Empty state
            Column {
                anchors.centerIn: parent
                visible: root.filteredItems.length === 0
                spacing: 6

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: ShellState.launcherTab === "terminals" ? "󰆍" : "󰍉"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 28
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.query.length > 0
                        ? "No matches for \"" + root.query + "\""
                        : ShellState.launcherTab === "terminals"
                            ? "No open kitty terminals"
                            : ShellState.launcherTab === "windows"
                                ? "No other open applications"
                                : "No applications found"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                }
            }
        }
    }
}
