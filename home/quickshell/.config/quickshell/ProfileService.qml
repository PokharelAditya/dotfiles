pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zero-polling ASUS platform profile service backed by asusd.service D-Bus signals.
Singleton {
    id: root

    property bool available: false
    property bool sleeping: false
    property string profile: "balanced" // "quiet" | "balanced" | "performance"

    readonly property string scriptPath: Qt.resolvedUrl("scripts/asusd-profile.py").toString().replace(/^file:\/\//, "")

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

    function cycle(): void {
        if (!available)
            return;
        Quickshell.execDetached([
            "busctl", "call",
            "xyz.ljones.Asusd", "/xyz/ljones",
            "xyz.ljones.Platform", "NextPlatformProfile"
        ]);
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
