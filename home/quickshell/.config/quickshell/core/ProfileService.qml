pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Zero-polling ASUS platform profile + Aura keyboard backlight service backed by asusd.service D-Bus signals.
Singleton {
    id: root

    property bool available: false
    property bool sleeping: false
    property string profile: "balanced" // "quiet" | "balanced" | "performance"

    // ASUS Keyboard Backlight (via asusd Aura D-Bus + kernel LED fallback)
    property bool kbdAvailable: false
    property int kbdLevel: 0 // 0=Off, 1=Low, 2=Med, 3=High
    property int kbdMax: 3
    property string auraPath: "/xyz/ljones/aura/tuf"

    property bool _kbdSettled: false
    property int _lastKbdLevel: -1

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/asusd-profile.py").toString().replace(/^file:\/\//, "")

    readonly property string icon: {
        if (profile === "quiet")
            return "󰌪";
        if (profile === "performance")
            return "󰓅";
        return "󰗑";
    }

    readonly property string label: {
        if (profile === "quiet")
            return "Quiet";
        if (profile === "performance")
            return "Performance";
        return "Balanced";
    }

    readonly property string kbdIcon: kbdLevel <= 0 ? "󰌐" : "󰌌"

    readonly property string kbdLabel: {
        if (kbdLevel <= 0)
            return "Off";
        if (kbdMax === 3) {
            if (kbdLevel === 1) return "Low";
            if (kbdLevel === 2) return "Med";
            return "High";
        }
        return Math.round(kbdLevel * 100 / Math.max(1, kbdMax)) + "%";
    }

    readonly property int kbdPercent: kbdMax > 0 ? Math.round(kbdLevel * 100 / kbdMax) : 0

    Timer {
        interval: 1000
        running: true
        onTriggered: {
            root._lastKbdLevel = root.kbdLevel;
            root._kbdSettled = true;
        }
    }

    function _applyKbdLevel(lvl: int, fromUser: bool): void {
        const clamped = Math.max(0, Math.min(root.kbdMax, lvl));
        const changed = clamped !== root.kbdLevel;
        root.kbdLevel = clamped;
        if (!root._kbdSettled) {
            root._lastKbdLevel = clamped;
            return;
        }
        if (changed || (fromUser && clamped !== root._lastKbdLevel)) {
            root._lastKbdLevel = clamped;
            ShellState.triggerKbdFocus();
        }
    }

    function openRogControl(): void {
        Quickshell.execDetached(Settings.rogControlCommand);
    }

    function cycle(): void {
        if (!available)
            return;
        Quickshell.execDetached([
            "busctl", "call",
            "xyz.ljones.Asusd", "/xyz/ljones",
            "xyz.ljones.Platform", "NextPlatformProfile"
        ]);
    }

    function setKbdBacklight(level: int): void {
        if (!kbdAvailable)
            return;
        const clamped = Math.max(0, Math.min(kbdMax, Math.round(level)));
        if (clamped !== kbdLevel) {
            kbdLevel = clamped;
            _lastKbdLevel = clamped;
        }
        ShellState.triggerKbdFocus();
        if (auraPath && auraPath.length > 0) {
            Quickshell.execDetached([
                "busctl", "set-property",
                "xyz.ljones.Asusd", auraPath,
                "xyz.ljones.Aura", "Brightness", "u", String(clamped)
            ]);
        } else {
            const names = ["off", "low", "med", "high"];
            Quickshell.execDetached(["asusctl", "leds", "set", names[Math.min(3, clamped)]]);
        }
    }

    function adjustKbdBacklight(delta: int): void {
        if (!kbdAvailable || delta === 0)
            return;
        setKbdBacklight(kbdLevel + delta);
    }

    function cycleKbdBacklight(): void {
        if (!kbdAvailable)
            return;
        setKbdBacklight((kbdLevel + 1) % (kbdMax + 1));
    }

    // Reload sysfs LED file when udevadm reports a kernel LED change (e.g. EC Fn key!)
    function refreshKbdFromSysfs(): void {
        kbdSysfsFile.reload();
    }

    FileView {
        id: kbdSysfsFile
        path: "/sys/class/leds/asus::kbd_backlight/brightness"
        printErrors: false
        onLoaded: {
            const raw = text().trim();
            if (raw === "")
                return;
            const v = parseInt(raw, 10);
            if (!isNaN(v)) {
                root.kbdAvailable = true;
                root._applyKbdLevel(v, false);
            }
        }
    }

    // Ensure only 1 asusd-profile.py listener is alive even after hot-reloads
    property bool _cleanedOld: false
    Process {
        id: cleanupOld
        command: ["sh", "-c", "pkill -f 'scripts/asusd-profile\\.py' 2>/dev/null || true"]
        running: true
        onExited: root._cleanedOld = true
    }

    Process {
        id: listener
        command: ["python3", root.scriptPath]
        running: root._cleanedOld
        stdout: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (!line)
                    return;
                try {
                    const d = JSON.parse(line);
                    if (typeof d.sleeping === "boolean") root.sleeping = d.sleeping;
                    if (typeof d.available === "boolean") root.available = d.available;
                    if (d.profile)
                        root.profile = d.profile;
                    if (typeof d.auraPath === "string" && d.auraPath.length > 0)
                        root.auraPath = d.auraPath;
                    if (typeof d.kbdMax === "number" && d.kbdMax > 0)
                        root.kbdMax = d.kbdMax;
                    if (typeof d.kbdAvailable === "boolean")
                        root.kbdAvailable = d.kbdAvailable;
                    if (typeof d.kbdBrightness === "number")
                        root._applyKbdLevel(d.kbdBrightness, false);
                } catch (e) {}
            }
        }
        onExited: restartTimer.restart()
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: {
            if (!listener.running)
                listener.running = true;
        }
    }
}
