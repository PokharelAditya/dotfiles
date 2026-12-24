pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

Singleton {
    id: root

    // Active island mode on the main display:
    // "bar" | "launcher" | "notifications" | "power" | "toast" | "capture" |
    // "clipboard" | "calculator" | "media" | "calendar" | "weather" | "timer" |
    // "perf" | "controls"
    property string mode: "bar"
    property string launcherTab: "apps" // "apps" | "windows"
    property string captureTab: "screenshot"
    property string clipboardTab: "text"
    property string timerTab: "timer"

    property bool barsVisible: true
    property bool perfBarsVisible: true
    property bool locked: false
    property bool trayMenuOpen: false
    signal toggleTrayRequested()
    property int launcherOpenRevision: 0
    property int clipboardOpenRevision: 0
    property int mediaPulseRevision: 0
    property int volumeFocusRevision: 0
    property int brightnessFocusRevision: 0
    property int kbdFocusRevision: 0

    // Live main bar geometry (for LockScreen morphing + responsive side performance bars!)
    property real barX: 790
    property real barY: Settings.topMargin
    property real barWidth: 380
    property real barHeight: Settings.barHeight
    property real barRadius: Settings.barHeight / 2
    property real mainBarLeft: 760
    property real mainBarRight: 1160
    property real mainScreenWidth: 1920

    // Dynamically resolved main bar monitor following user's last-set priority order
    readonly property string mainMonitorName: {
        const screens = Quickshell.screens.filter(s => !Settings.excludedOutputs.includes(s.name));
        if (screens.length === 0)
            return "";
        const available = screens.map(s => s.name);
        const prio = StateStore.monitorPriority;
        if (Array.isArray(prio)) {
            for (let i = 0; i < prio.length; i++) {
                if (available.includes(prio[i]))
                    return prio[i];
            }
        }
        for (let i = 0; i < Settings.laptopOutputs.length; i++) {
            if (available.includes(Settings.laptopOutputs[i]))
                return Settings.laptopOutputs[i];
        }
        return available[0];
    }

    function isMainMonitor(output: string): bool {
        return output !== "" && output === mainMonitorName;
    }

    function setMainMonitor(name: string): bool {
        const available = Quickshell.screens.map(s => s.name);
        if (!available.includes(name))
            return false;
        StateStore.promoteMonitor(name);
        return true;
    }

    function cycleMainMonitor(): string {
        const screens = Quickshell.screens.filter(s => !Settings.excludedOutputs.includes(s.name));
        if (screens.length <= 1)
            return mainMonitorName;
        const idx = screens.findIndex(s => s.name === mainMonitorName);
        const next = screens[(idx + 1) % screens.length].name;
        StateStore.promoteMonitor(next);
        return next;
    }

    readonly property bool modalOpen: mode !== "bar" && mode !== "toast"

    function toggleBars(): void {
        if (locked)
            return;
        if (barsVisible) {
            mode = "bar";
            trayMenuOpen = false;
            barsVisible = false;
        } else {
            barsVisible = true;
        }
    }

    function togglePerfBars(): void {
        if (locked || !barsVisible)
            return;
        perfBarsVisible = !perfBarsVisible;
    }

    function toggleSystemTray(): void {
        if (locked)
            return;
        barsVisible = true;
        closeOverlay();
        toggleTrayRequested();
    }

    function setPerfBars(enabled: bool): void {
        if (locked)
            return;
        if (enabled && !barsVisible)
            return;
        perfBarsVisible = enabled;
    }

    function _toggleOrOpen(target: string): void {
        if (locked)
            return;
        if (!barsVisible)
            barsVisible = true;
        if (mode === target) {
            mode = "bar";
            return;
        }
        trayMenuOpen = false;
        mode = target;
    }

    function openLauncher(tab = ""): void {
        if (locked)
            return;
        if (!barsVisible)
            barsVisible = true;
        const normTab = tab === "terminals" ? "windows" : tab;
        if (mode === "launcher" && (!normTab || launcherTab === normTab)) {
            mode = "bar";
            return;
        }
        if (normTab === "apps" || normTab === "windows")
            launcherTab = normTab;
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        launcherOpenRevision += 1;
        trayMenuOpen = false;
        mode = "launcher";
    }

    function focusWindow(address: string): void {
        if (locked || !address)
            return;
        // Let the layer surface commit its release of exclusive keyboard focus first.
        closeOverlay();
        windowFocus.address = address;
        windowFocus.restart();
    }

    Timer {
        id: windowFocus
        property string address
        interval: 65
        onTriggered: {
            if (root.locked || root.modalOpen)
                return;
            const win = Hyprland.toplevels.values.find(w => w.address === address);
            if (!win)
                return;
            const monitor = win.monitor;
            const special = monitor?.lastIpcObject?.specialWorkspace?.name || "";
            const workspace = win.workspace?.name || "";
            const lua = Hyprland.usingLua;
            if (monitor && monitor !== Hyprland.focusedMonitor)
                Hyprland.dispatch(lua ? "hl.dsp.focus({ monitor = " + JSON.stringify(monitor.name) + " })"
                                       : "focusmonitor " + monitor.name);
            // A visible special workspace can cover a normal window on this output.
            if (workspace !== special && (workspace.startsWith("special:") || special.startsWith("special:"))) {
                const name = (workspace.startsWith("special:") ? workspace : special).slice(8);
                Hyprland.dispatch(lua ? "hl.dsp.workspace.toggle_special(" + JSON.stringify(name) + ")"
                                       : "togglespecialworkspace " + name);
            }
            const selector = "address:" + (address.startsWith("0x") ? address : "0x" + address);
            Hyprland.dispatch(lua ? "hl.dsp.focus({ window = " + JSON.stringify(selector) + " })"
                                   : "focuswindow " + selector);
        }
    }

    function openNotifications(): void {
        _toggleOrOpen("notifications");
    }

    function openPower(): void {
        _toggleOrOpen("power");
    }

    function openControls(): void {
        _toggleOrOpen("controls");
    }

    function openCapture(tab = ""): void {
        if (locked)
            return;
        if (!barsVisible)
            barsVisible = true;
        if (tab !== "")
            captureTab = tab;
        if (mode === "capture" && tab === "") {
            mode = "bar";
            return;
        }
        trayMenuOpen = false;
        mode = "capture";
    }

    function openClipboard(tab = ""): void {
        if (locked)
            return;
        if (!barsVisible)
            barsVisible = true;
        if (tab !== "")
            clipboardTab = tab;
        if (mode === "clipboard" && tab === "") {
            mode = "bar";
            return;
        }
        clipboardOpenRevision += 1;
        trayMenuOpen = false;
        mode = "clipboard";
    }

    function openCalculator(): void {
        _toggleOrOpen("calculator");
    }

    function openMedia(): void {
        _toggleOrOpen("media");
    }

    function openCalendar(): void {
        _toggleOrOpen("calendar");
    }

    function openWeather(): void {
        _toggleOrOpen("weather");
    }

    function openPerf(): void {
        _toggleOrOpen("perf");
    }

    function openTimer(tab = ""): void {
        if (locked)
            return;
        if (!barsVisible)
            barsVisible = true;
        if (tab !== "")
            timerTab = tab;
        if (mode === "timer" && tab === "") {
            mode = "bar";
            return;
        }
        trayMenuOpen = false;
        mode = "timer";
    }

    function showToast(): void {
        if (locked || modalOpen)
            return;
        mode = "toast";
    }

    function closeToast(): void {
        if (mode === "toast")
            mode = "bar";
    }

    function closeOverlay(): void {
        mode = "bar";
    }

    function triggerMediaPulse(): void {
        mediaPulseRevision += 1;
    }

    function triggerVolumeFocus(): void {
        volumeFocusRevision += 1;
    }

    function triggerBrightnessFocus(): void {
        brightnessFocusRevision += 1;
    }

    function triggerKbdFocus(): void {
        kbdFocusRevision += 1;
    }

    function lockScreen(): void {
        mode = "bar";
        trayMenuOpen = false;
        locked = true;
    }

    function unlockScreen(): void {
        locked = false;
    }
}
