pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Runs scripts/perf-daemon.py ONLY when performance bars or the performance detail panel are visible.
Singleton {
    id: root

    property int cpuUsage: 0
    property int cpuTemp: 0
    property real cpuFreqGhz: 0.0
    property real cpuPowerW: 0.0

    property int memUsage: 0
    property real memUsedGb: 0.0
    property real memTotalGb: 0.0

    property int swapUsage: 0
    property real swapUsedGb: 0.0
    property real swapTotalGb: 0.0

    property int diskUsage: 0
    property real diskUsedGb: 0.0
    property real diskTotalGb: 0.0

    property int cpuFan: -1
    property int cpuFanPct: 0
    property int gpuFan: -1
    property int gpuFanPct: 0

    property bool dgpuAvailable: false
    property int gpuUsage: 0
    property int gpuTemp: 0
    property int gpuVram: 0
    property real gpuVramUsedGb: 0.0
    property real gpuVramTotalGb: 0.0
    property int gpuFreqMhz: 0
    property real gpuPowerW: 0.0

    property bool barsNeeded: false
    readonly property bool detailed: ShellState.mode === "perf"
    readonly property bool active: StateStore.loaded && !ShellState.locked && !ProfileService.sleeping
        && (barsNeeded || detailed)
    readonly property string scriptPath: Qt.resolvedUrl("../scripts/perf-daemon.py").toString().replace(/^file:\/\//, "")

    // Update the live reader without spawning a new interpreter for every
    // panel transition. Closing the pipe on reload also retires the old reader.
    onDetailedChanged: {
        if (daemon.processId > 0)
            daemon.write(detailed ? "p" : "b");
    }

    Process {
        id: daemon
        command: ["python3", root.scriptPath, "--controlled"]
        stdinEnabled: true
        running: root.active
        onStarted: write(root.detailed ? "p" : "b")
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
                    if (d.cpuFreqGhz === undefined)
                        return;
                    root.cpuFreqGhz = d.cpuFreqGhz;
                    root.cpuPowerW = d.cpuPowerW ?? 0.0;
                    root.memUsedGb = d.memUsedGb ?? 0.0;
                    root.memTotalGb = d.memTotalGb ?? 0.0;
                    root.swapUsage = d.swapUsage ?? 0;
                    root.swapUsedGb = d.swapUsedGb ?? 0.0;
                    root.swapTotalGb = d.swapTotalGb ?? 0.0;
                    root.diskUsage = d.diskUsage ?? 0;
                    root.diskUsedGb = d.diskUsedGb ?? 0.0;
                    root.diskTotalGb = d.diskTotalGb ?? 0.0;
                    root.cpuFanPct = d.cpuFanPct ?? 0;
                    root.gpuFanPct = d.gpuFanPct ?? 0;
                    root.gpuVramUsedGb = d.gpuVramUsedGb ?? 0.0;
                    root.gpuVramTotalGb = d.gpuVramTotalGb ?? 0.0;
                    root.gpuFreqMhz = d.gpuFreqMhz ?? 0;
                    root.gpuPowerW = d.gpuPowerW ?? 0.0;
                } catch (e) {}
            }
        }
    }
}
