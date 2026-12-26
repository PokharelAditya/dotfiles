pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "../.."
import "../widgets"

// App Launcher with:
// 1) All Apps tab with persistent Sort Modes: Recent | Most Used | A-Z
// 2) Single Open Windows tab grouped/categorized by app (e.g. 5 Kitties together, 2 Brave together)
// Stores only pure JSON-safe primitives in ListView model (Qt 6.12 crash-safe!).
FocusScope {
    id: root

    property string query: ""
    property int currentIndex: 0
    property int openRevision: ShellState.launcherOpenRevision
    readonly property bool windowsTab: ShellState.launcherTab === "windows"
    readonly property var filteredItems: windowsTab ? windowsPage.items : appsPage.items
    readonly property ListView listView: (windowsTab ? windowsPage.item : appsPage.item)?.view ?? null
    property real tabPosition: windowsTab ? 1 : 0

    Behavior on tabPosition {
        NumberAnimation { duration: 265; easing.type: Easing.InOutCubic }
    }

    function firstSelectableIndex(items: var): int {
        for (let i = 0; i < items.length; i++) {
            if (items[i].kind !== "header")
                return i;
        }
        return -1;
    }

    function resetSelection(): void {
        currentIndex = firstSelectableIndex(filteredItems);
        listView?.positionViewAtBeginning();
    }

    function resetAndFocus(): void {
        query = "";
        resetSelection();
        searchInput.forceActiveFocus();
    }

    onOpenRevisionChanged: Qt.callLater(resetAndFocus)
    Component.onCompleted: Qt.callLater(resetAndFocus)

    Connections {
        target: ShellState
        function onLauncherTabChanged(): void {
            root.resetSelection();
            searchInput.forceActiveFocus();
        }
    }

    function toplevelClass(t: HyprlandToplevel): string {
        return t.wayland?.appId || t.lastIpcObject?.class || t.lastIpcObject?.initialClass || "Window";
    }

    function toplevelTitle(t: HyprlandToplevel): string {
        return t.title || t.wayland?.title || t.lastIpcObject?.title || toplevelClass(t);
    }

    function prettyAppName(cls: string): string {
        if (!cls)
            return "Window";
        const entry = DesktopEntries.heuristicLookup(cls);
        if (entry?.name)
            return entry.name;
        const cleaned = cls.includes(".") ? cls.split(".").pop() : cls;
        return cleaned.charAt(0).toUpperCase() + cleaned.slice(1);
    }

    function iconForApp(iconName: string): string {
        if (!iconName)
            return "";
        if (iconName.startsWith("/"))
            return "file://" + iconName;
        if (iconName.startsWith("file:") || iconName.startsWith("image:"))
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

    readonly property var allDesktopApps: DesktopEntries.applications.values.filter(a => a && !a.noDisplay)
    readonly property var allOpenWindows: Hyprland.toplevels.values.filter(t => !!t)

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

    function itemsForTab(tab: string): var {
        const q = query.trim().toLowerCase();

        if (tab === "apps") {
            const sortMode = StateStore.launcherSort;
            const usageMap = StateStore.appUsage || ({});
            const matches = [];
            for (const app of allDesktopApps) {
                const appKey = String(app.id || app.name || "");
                const extra = [app.genericName || "", app.comment || "", app.id || "", (app.keywords || []).join(" ")].join(" ");
                if (scoreMatch(q, app.name || "", extra) > 0) {
                    const stats = usageMap[appKey] || { count: 0, lastOpened: 0 };
                    matches.push({
                        kind: "app",
                        appKey: appKey,
                        title: String(app.name || app.id || ""),
                        subtitle: String(app.genericName || app.comment || ""),
                        icon: iconForApp(app.icon),
                        badge: "",
                        monitor: "",
                        address: "",
                        count: Number(stats.count) || 0,
                        lastOpened: Number(stats.lastOpened) || 0
                    });
                }
            }
            // Search narrows the list without changing the user's ordering.
            if (sortMode === "recent") {
                matches.sort((a, b) =>
                    (b.lastOpened - a.lastOpened)
                    || (b.count - a.count)
                    || a.title.localeCompare(b.title)
                );
            } else if (sortMode === "frequent") {
                matches.sort((a, b) =>
                    (b.count - a.count)
                    || (b.lastOpened - a.lastOpened)
                    || a.title.localeCompare(b.title)
                );
            } else {
                matches.sort((a, b) => a.title.localeCompare(b.title));
            }
            return matches;
        }

        // Open Windows tab: grouped & categorized by application!
        const groups = ({});
        for (const t of allOpenWindows) {
            const cls = toplevelClass(t);
            const title = toplevelTitle(t);
            const groupName = prettyAppName(cls);
            const groupKey = groupName.toLowerCase();
            const wsName = t.workspace?.name || "";
            const wsId = t.workspace?.id ?? 9999;
            const monName = t.monitor?.name || "";
            const sc = scoreMatch(q, title, groupName + " " + cls + " " + wsName + " " + monName);
            if (sc <= 0)
                continue;

            if (!groups[groupKey]) {
                groups[groupKey] = {
                    key: groupKey,
                    label: groupName,
                    icon: iconForClass(cls),
                    bestScore: sc,
                    windows: []
                };
            } else if (sc > groups[groupKey].bestScore) {
                groups[groupKey].bestScore = sc;
            }

            groups[groupKey].windows.push({
                kind: "window",
                score: sc,
                appKey: "",
                title: String(title),
                subtitle: monName ? (cls + " · " + monName) : String(cls),
                icon: iconForClass(cls),
                badge: wsName.startsWith("special:") ? wsName.slice(8) : (wsName ? "WS " + wsName : ""),
                monitor: String(monName),
                address: String(t.address || ""),
                wsId: wsId
            });
        }

        const groupList = Object.values(groups);
        groupList.sort((a, b) => {
            if (q.length > 0 && b.bestScore !== a.bestScore)
                return b.bestScore - a.bestScore;
            if (b.windows.length !== a.windows.length)
                return b.windows.length - a.windows.length;
            return a.label.localeCompare(b.label);
        });

        const flat = [];
        for (const grp of groupList) {
            grp.windows.sort((a, b) =>
                (q.length > 0 ? (b.score - a.score) : 0)
                || (a.wsId - b.wsId)
                || a.title.localeCompare(b.title)
            );
            flat.push({
                kind: "header",
                score: grp.bestScore,
                appKey: grp.key,
                title: grp.label,
                subtitle: "",
                icon: grp.icon,
                badge: String(grp.windows.length),
                monitor: "",
                address: ""
            });
            for (const w of grp.windows)
                flat.push(w);
        }
        return flat;
    }

    onFilteredItemsChanged: {
        if (currentIndex < 0 || currentIndex >= filteredItems.length || filteredItems[currentIndex]?.kind === "header")
            currentIndex = firstSelectableIndex(filteredItems);
    }

    function moveSelection(delta: int): void {
        const items = filteredItems;
        const len = items.length;
        if (len === 0)
            return;
        let idx = currentIndex;
        if (idx < 0 || idx >= len)
            idx = delta > 0 ? -1 : len;
        for (let step = 0; step < len; step++) {
            idx = (idx + delta + len) % len;
            if (items[idx].kind !== "header") {
                currentIndex = idx;
                listView?.positionViewAtIndex(currentIndex, ListView.Contain);
                return;
            }
        }
    }

    function setSort(mode: string): void {
        StateStore.setLauncherSort(mode);
        resetSelection();
        searchInput.forceActiveFocus();
    }

    function launchItem(item: var): void {
        if (!item || item.kind === "header")
            return;
        if (item.kind === "app") {
            const app = allDesktopApps.find(a => String(a.id || a.name || "") === item.appKey);
            if (!app)
                return;
            StateStore.recordAppLaunch(item.appKey);
            ShellState.closeOverlay();
            if (app.runInTerminal && app.command && app.command.length > 0) {
                Quickshell.execDetached(Settings.terminalCommand.concat(["-e"]).concat(app.command));
            } else {
                app.execute();
            }
            return;
        }
        if (item.kind === "window")
            ShellState.focusWindow(item.address);
    }

    function closeWindow(item: var): void {
        if (!item || item.kind !== "window" || !item.address)
            return;
        const t = allOpenWindows.find(w => w.address === item.address);
        if (!t)
            return;
        if (t.wayland) {
            t.wayland.close();
        } else {
            const selector = "address:" + (t.address.startsWith("0x") ? t.address : "0x" + t.address);
            Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.window.close({ window = " + JSON.stringify(selector) + " })"
                                                 : "closewindow " + selector);
        }
    }

    function handleKey(event: var): void {
        const matches = action => Keybinds.matches("launcher", action, event);
        const apps = ShellState.launcherTab === "apps";
        if (matches("up"))
            moveSelection(-1);
        else if (matches("down"))
            moveSelection(1);
        else if (matches("nextTab") || matches("prevTab"))
            ShellState.launcherTab = apps ? "windows" : "apps";
        else if (matches("leftTab"))
            ShellState.launcherTab = "apps";
        else if (matches("rightTab"))
            ShellState.launcherTab = "windows";
        else if (apps && matches("sortRecent"))
            setSort("recent");
        else if (apps && matches("sortAlpha"))
            setSort("alpha");
        else if (apps && matches("sortFrequent"))
            setSort("frequent");
        else if (!apps && matches("closeWindow")) {
            if (!event.isAutoRepeat)
                closeWindow(filteredItems[currentIndex]);
        } else if (matches("activate")) {
            if (!event.isAutoRepeat)
                launchItem(filteredItems[currentIndex]);
        } else if (matches("close")) {
            ShellState.closeOverlay();
        } else {
            return;
        }
        event.accepted = true;
    }

    // Seamless top-edge accent wash (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 92
        opacity: 0.12
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.windowsTab ? Theme.tertiary : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 14
        spacing: 10
        z: 1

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
                            : "Search open windows by app or title..."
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
                        // Intercept e.g. Ctrl+A before TextInput's native editing shortcuts.
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: event => root.handleKey(event)
                        onTextChanged: {
                            root.query = text;
                            root.resetSelection();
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

        // 2 Clean Segmented Tabs: All Apps | Open Windows (grouped by app!)
        Item {
            width: parent.width
            height: 32

            Rectangle {
                width: (parent.width - 8) / 2
                height: parent.height
                radius: 10
                x: (width + 8) * root.tabPosition
                color: Theme.chipActive
                border.width: 1
                border.color: Theme.borderStrong
            }

            Repeater {
                model: [
                    { id: "apps", icon: "󰀻", label: "All Apps", count: root.allDesktopApps.length },
                    { id: "windows", icon: "󰖯", label: "Open Windows", count: root.allOpenWindows.length }
                ]

                Rectangle {
                    id: tabBtn
                    required property var modelData
                    required property int index
                    readonly property bool active: ShellState.launcherTab === modelData.id

                    width: (parent.width - 8) / 2
                    x: (width + 8) * index
                    height: parent.height
                    radius: 10
                    color: active ? Theme.transparent : tabMouse.containsMouse ? Theme.hover : Theme.chipSurface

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
    }

    // A shared timeline moves both pages and the selected tab. Only keep the
    // outgoing model alive until its last row slides out of the viewport.
    Item {
        anchors.top: header.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottomMargin: 14
        clip: true

        Loader {
            id: appsPage
            active: !root.windowsTab || root.tabPosition < 1
            enabled: !root.windowsTab
            readonly property var items: active ? root.itemsForTab("apps") : []
            sourceComponent: resultsPage
            x: -root.tabPosition * (width + 14)
            y: sortRowBar.height + 10
            width: parent.width
            height: parent.height - y
        }

        Loader {
            id: windowsPage
            active: root.windowsTab || root.tabPosition > 0
            enabled: root.windowsTab
            readonly property var items: active ? root.itemsForTab("windows") : []
            sourceComponent: resultsPage
            x: (1 - root.tabPosition) * (width + 14)
            width: parent.width
            height: parent.height
        }

        // All Apps Sort Bar (Recent | Most Used | Alphabetical)
        Item {
            id: sortRowBar
            x: appsPage.x
            visible: appsPage.active
            enabled: appsPage.enabled
            width: parent.width
            height: 26

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: "Sort by"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.smallFontSize
                font.weight: Font.Medium
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [
                        { id: "recent", icon: "󰥔", label: "Recent" },
                        { id: "frequent", icon: "󰓎", label: "Most Opened" },
                        { id: "alpha", icon: "󰒺", label: "A–Z" }
                    ]

                    Rectangle {
                        id: sortChip
                        required property var modelData
                        readonly property bool active: StateStore.launcherSort === modelData.id

                        width: sortChipRow.implicitWidth + 16
                        height: 24
                        radius: 12
                        color: active ? Theme.chipActive : sortMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : Theme.transparent

                        Row {
                            id: sortChipRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: sortChip.modelData.icon
                                color: sortChip.active ? Theme.accent : Theme.subtle
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: sortChip.modelData.label
                                color: sortChip.active ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize
                                font.weight: sortChip.active ? Font.DemiBold : Font.Normal
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: sortMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setSort(sortChip.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // Results List (Apps OR App-Grouped Open Windows)
    Component {
        id: resultsPage

        Item {
            id: page
            readonly property alias view: results
            readonly property bool windows: parent === windowsPage
            readonly property var items: windows ? windowsPage.items : appsPage.items

            ListView {
                id: results
                anchors.fill: parent
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: page.items
                currentIndex: -1 // Selection is independent of wheel/trackpad scrolling.

                delegate: Item {
                    id: delegateRoot
                    required property var modelData
                    required property int index
                    readonly property bool isHeader: modelData.kind === "header"
                    readonly property bool selected: page.enabled && !isHeader && index === root.currentIndex

                    width: results.width
                    height: isHeader ? 28 : 44

                    // A) Category Group Header (Open Windows tab)
                    Item {
                        visible: delegateRoot.isHeader
                        anchors.fill: parent

                        Row {
                            id: grpHeaderRow
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Item {
                                width: 16
                                height: 16
                                anchors.verticalCenter: parent.verticalCenter

                                IconImage {
                                    id: hdrIcon
                                    anchors.fill: parent
                                    implicitSize: 16
                                    source: delegateRoot.modelData.icon
                                    visible: delegateRoot.modelData.icon !== "" && status !== Image.Error
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !hdrIcon.visible
                                    text: "󰖯"
                                    color: Theme.accent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                }
                            }

                            Text {
                                text: delegateRoot.modelData.title
                                textFormat: Text.PlainText
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize + 1
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                height: 16
                                width: Math.max(18, grpCntTxt.implicitWidth + 10)
                                radius: 8
                                color: Theme.chipActive
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    id: grpCntTxt
                                    anchors.centerIn: parent
                                    text: delegateRoot.modelData.badge
                                    color: Theme.accent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: grpHeaderRow.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            height: 1
                            color: Theme.separator
                        }
                    }

                    // B) App / Window Action Row
                    Rectangle {
                        id: rowItem
                        visible: !delegateRoot.isHeader
                        anchors.fill: parent
                        anchors.leftMargin: delegateRoot.modelData.kind === "window" ? 10 : 0
                        radius: 12
                        color: delegateRoot.selected ? Theme.chipActive : rowMouse.containsMouse ? Theme.hover : Theme.transparent
                        border.width: 1
                        border.color: delegateRoot.selected ? Theme.borderStrong : rowMouse.containsMouse ? Theme.border : Theme.transparent

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 100 }
                        }

                        // Crisp left selection accent pill
                        Rectangle {
                            visible: delegateRoot.selected
                            anchors.left: parent.left
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 20
                            radius: 1.5
                            color: Theme.accent
                        }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 11

                            // App / Window Icon inside subtle frosted squircle backing
                            Rectangle {
                                width: delegateRoot.modelData.kind === "window" ? 26 : 32
                                height: delegateRoot.modelData.kind === "window" ? 26 : 32
                                radius: delegateRoot.modelData.kind === "window" ? 8 : 9
                                color: delegateRoot.selected ? Qt.alpha(Theme.accent, 0.14) : Qt.alpha(Theme.foreground, 0.05)
                                anchors.verticalCenter: parent.verticalCenter

                                IconImage {
                                    id: itemIcon
                                    anchors.centerIn: parent
                                    width: delegateRoot.modelData.kind === "window" ? 18 : 24
                                    height: width
                                    implicitSize: width
                                    source: delegateRoot.modelData.icon
                                    visible: delegateRoot.modelData.icon !== "" && status !== Image.Error
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !itemIcon.visible
                                    text: delegateRoot.modelData.kind === "window" ? "󰖯" : "󰀻"
                                    color: Theme.accent
                                    font.family: Theme.iconFont
                                    font.pixelSize: delegateRoot.modelData.kind === "window" ? 14 : 18
                                }
                            }

                            // Title & Subtitle
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - (delegateRoot.modelData.kind === "window" ? 164 : 54)
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: delegateRoot.modelData.title
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Settings.fontSize
                                    font.weight: delegateRoot.selected ? Font.DemiBold : Font.Medium
                                }

                                Text {
                                    visible: delegateRoot.modelData.subtitle !== ""
                                    width: parent.width
                                    text: delegateRoot.modelData.subtitle
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: Theme.subtle
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Settings.smallFontSize
                                }
                            }

                            // Workspace pill + close button for open windows
                            Row {
                                id: windowActions
                                visible: delegateRoot.modelData.kind === "window"
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    visible: delegateRoot.modelData.badge !== ""
                                    height: 22
                                    width: Math.min(72, wsBadgeTxt.implicitWidth + 14)
                                    radius: 11
                                    color: Theme.chipSurface
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: wsBadgeTxt
                                        anchors.centerIn: parent
                                        text: delegateRoot.modelData.badge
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
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: event => {
                                            event.accepted = true;
                                            root.closeWindow(delegateRoot.modelData);
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            z: -1
                            acceptedButtons: windowActions.visible ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: {
                                if (page.parent?.x === 0)
                                    root.currentIndex = delegateRoot.index;
                            }
                            onClicked: event => {
                                if (event.button === Qt.RightButton)
                                    root.closeWindow(delegateRoot.modelData);
                                else
                                    root.launchItem(delegateRoot.modelData);
                            }
                        }
                    }
                }
            }

            // Empty state
            Column {
                anchors.centerIn: parent
                visible: page.items.length === 0
                spacing: 6

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.windows ? "󰖯" : "󰍉"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 28
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.query.length > 0
                        ? "No matches for \"" + root.query + "\""
                        : page.windows
                            ? "No open windows"
                            : "No applications found"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                }
            }
        }
    }

    // Keep the wheel target fixed above the moving delegate content.
    Item {
        anchors.fill: parent
        TouchpadScrollBoost {
            flickable: root.listView
            mouseStep: Keybinds.scroll.launcher.mouseStepPx
        }
    }

    // Intercept only horizontal two-finger motion. Leave vertical scrolling
    // and ordinary wheel notches to the fixed scroll target below.
    MouseArea {
        id: swipe
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property real distance: 0
        property bool switched: false

        Timer {
            id: swipeEnd
            interval: Keybinds.scroll.launcher.touchpadCooldownMs
            onTriggered: { swipe.distance = 0; swipe.switched = false; }
        }

        onWheel: event => {
            const cfg = Keybinds.scroll.launcher;
            const pixels = event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0;
            const dx = pixels ? event.pixelDelta.x : event.angleDelta.x / cfg.touchpadAngleScale;
            const dy = pixels ? event.pixelDelta.y : event.angleDelta.y / cfg.touchpadAngleScale;
            if (!Desktop.isTouchpadWheel(event) || Math.abs(dx) <= Math.abs(dy) * 1.25) {
                event.accepted = false;
                return;
            }
            event.accepted = true;
            swipeEnd.restart();
            if (switched)
                return;
            if (distance * dx < 0)
                distance = 0;
            distance += dx;
            if (Math.abs(distance) >= cfg.touchpadThreshold) {
                switched = true;
                ShellState.launcherTab = distance < 0 ? "windows" : "apps";
            }
        }
    }
}
