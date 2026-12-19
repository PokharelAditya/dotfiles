pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Runs scripts/perf-daemon.py ONLY when both main bar and performance bars are visible.
Singleton {
    id: root

    property int cpuUsage: 0
    property int cpuTemp: 0
    property int memUsage: 0
    property int cpuFan: -1
    property int gpuFan: -1
    property bool dgpuAvailable: false
    property int gpuUsage: 0
    property int gpuTemp: 0
    property int gpuVram: 0

    readonly property bool active: ShellState.barsVisible && ShellState.perfBarsVisible && !ShellState.locked
    readonly property string scriptPath: Qt.resolvedUrl("scripts/perf-daemon.py").toString().replace(/^file:\/\//, "")

    Process {
        id: daemon
        command: ["python3", root.scriptPath]
        running: root.active
        stdout: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (!line)
                    return;
                try {
                    const d = JSON.parse(line);
                    root.cpuUsage = d.cpuUsage ?? 0;
                    root.cpuTemp = d.cpuTemp ?? 0;
                    root.memUsage = d.memUsage ?? 0;
                    root.cpuFan = d.cpuFan ?? -1;
                    root.gpuFan = d.gpuFan ?? -1;
                    root.dgpuAvailable = !!d.dgpuAvailable;
                    root.gpuUsage = d.gpuUsage ?? 0;
                    root.gpuTemp = d.gpuTemp ?? 0;
                    root.gpuVram = d.gpuVram ?? 0;
                } catch (e) {}
            }
        }
    }
}
