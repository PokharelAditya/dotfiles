pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import ".."

// Panel preferences are passed explicitly by CapturePanel. Direct IPC calls
// always snapshot the focused output and skip the panel's countdown.
Singleton {
    id: root

    property bool busy: false
    property int screenshotDelaySec: 0 // 0 | 3 | 5 seconds delay before capture
    property string screenshotOutput: ""
    property string recordingOutput: ""
    readonly property var outputs: Quickshell.screens.map(s => s.name)
    readonly property string activeOutput: Hyprland.focusedMonitor?.name || ShellState.mainMonitorName || outputs[0] || ""
    property bool recording: false
    property int recordSeconds: 0
    property string recordFilePath: ""
    property string recordTargetLabel: ""
    property bool stopping: false
    readonly property int recorderPid: recorderProc.processId || 0
    property string recordError: ""

    readonly property string captureScript: Qt.resolvedUrl("../scripts/capture.py").toString().replace(/^file:\/\//, "")

    function panelOutput(record: bool): string {
        const selected = record ? recordingOutput : screenshotOutput;
        return outputs.includes(selected) ? selected : (ShellState.mainMonitorName || outputs[0] || "");
    }

    function cycleOutput(record: bool): void {
        if (outputs.length < 2)
            return;
        const next = outputs[(outputs.indexOf(panelOutput(record)) + 1) % outputs.length];
        if (record)
            recordingOutput = next;
        else
            screenshotOutput = next;
    }

    readonly property string recordElapsedText: {
        const mins = Math.floor(recordSeconds / 60);
        const secs = recordSeconds % 60;
        return (mins < 10 ? "0" : "") + mins + ":" + (secs < 10 ? "0" : "") + secs;
    }

    function cycleScreenshotDelay(): void {
        if (screenshotDelaySec === 0)
            screenshotDelaySec = 3;
        else if (screenshotDelaySec === 3)
            screenshotDelaySec = 5;
        else
            screenshotDelaySec = 0;
    }

    function takeScreenshot(mode: string, output = "", delaySec = 0): void {
        if (busy || ShellState.locked || regionPickProc.running)
            return;
        const mon = mode === "monitor" ? (output || activeOutput) : "";
        busy = true;
        busyWatchdog.restart();
        const wasOpen = ShellState.mode !== "bar";
        Notifications.dismissToast();
        if (wasOpen)
            ShellState.closeOverlay();

        const saveFlag = StateStore.screenshotSave ? "1" : "0";
        const copyFlag = StateStore.screenshotCopy ? "1" : "0";
        // Let slurp finish before starting a region/window countdown. A full
        // display has already been selected, so it can wait here without a process.
        pendingShotArgs = ["python3", captureScript, mode, saveFlag, copyFlag, mon,
                           String(mode === "monitor" ? 0 : delaySec)];
        const wait = (wasOpen ? Settings.panelCloseDuration + 60 : 0) + (mode === "monitor" ? delaySec * 1000 : 0);
        if (wait > 0) {
            shotDelayTimer.interval = wait;
            shotDelayTimer.restart();
        } else {
            shotProc.exec(pendingShotArgs);
        }
    }

    property var pendingShotArgs: []

    Connections {
        target: ShellState
        function onLockedChanged(): void {
            if (!ShellState.locked)
                return;
            shotDelayTimer.stop();
            recordStartTimer.stop();
            if (shotProc.running)
                shotProc.signal(2);
            else
                root.busy = false;
            if (regionPickProc.running)
                regionPickProc.signal(2);
        }
    }

    Timer {
        id: shotDelayTimer
        interval: 15
        onTriggered: {
            if (ShellState.locked)
                root.busy = false;
            else
                shotProc.exec(root.pendingShotArgs);
        }
    }

    // Safety watchdog so busy can never get permanently stuck
    Timer {
        id: busyWatchdog
        interval: 45000
        onTriggered: {
            if (root.busy && !shotProc.running)
                root.busy = false;
        }
    }

    Process {
        id: shotProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                busyWatchdog.stop();
                const raw = text.trim();
                if (!raw)
                    return;
                try {
                    const res = JSON.parse(raw);
                    if (res.cancelled)
                        return;
                    if (!res.ok) {
                        Notifications.pushInternal("Screenshot", "Capture failed", res.error || "Unknown error");
                        return;
                    }
                    const parts = [];
                    if (res.copied)
                        parts.push("Copied to clipboard");
                    if (res.saved)
                        parts.push("Saved: " + res.saved.replace(StateStore.homeDir, "~"));
                    Notifications.pushInternal(
                        "Screenshot",
                        "Screenshot captured (" + res.mode + ")",
                        parts.join(" · "),
                        res.preview || ""
                    );
                } catch (e) {
                    console.warn("CaptureService: bad JSON:", raw);
                }
            }
        }
        onExited: (code, status) => {
            root.busy = false;
            busyWatchdog.stop();
        }
    }

    // === SCREEN RECORDING ===
    function startRecording(mode: string, output = ""): void {
        if (recording || busy || ShellState.locked || recordStartTimer.running || regionPickProc.running)
            return;
        pendingRecordTarget = mode === "region" ? "" : (output || activeOutput);
        const wasOpen = ShellState.mode !== "bar";
        if (wasOpen) {
            ShellState.closeOverlay();
            recordStartTimer.restart();
        } else {
            _beginRecording();
        }
    }

    property string pendingRecordTarget: ""
    Timer {
        id: recordStartTimer
        interval: Settings.panelCloseDuration + 60
        onTriggered: root._beginRecording()
    }

    function _beginRecording(): void {
        if (ShellState.locked)
            return;
        if (pendingRecordTarget)
            _launchRecorder(pendingRecordTarget, pendingRecordTarget);
        else
            regionPickProc.exec(["sh", "-c", "exec slurp -f '%wx%h+%x+%y' < /dev/null"]);
    }

    function _launchRecorder(target: string, label: string): void {
        if (ShellState.locked || recording)
            return;
        const now = new Date();
        const pad = n => (n < 10 ? "0" : "") + n;
        const ts = now.getFullYear() + "-" + pad(now.getMonth() + 1) + "-" + pad(now.getDate())
            + "-" + pad(now.getHours()) + "-" + pad(now.getMinutes()) + "-" + pad(now.getSeconds());
        const outPath = Settings.videosDir + "/recording-" + ts + ".mp4";

        // One mixed track is audible in normal players; two -a flags create
        // separate selectable tracks, with only the first played by default.
        const audio = [];
        if (StateStore.recordAudioOutput)
            audio.push("default_output");
        if (StateStore.recordAudioInput)
            audio.push("default_input");
        const args = ["python3", captureScript, "record", target, String(StateStore.recordFps),
                      StateStore.recordQuality, outPath, audio.join("|")];

        stopping = false;
        recordError = "";
        recordFilePath = outPath;
        recordTargetLabel = label;
        recordSeconds = 0;
        recording = true;
        recordTimer.restart();
        recorderProc.exec(args);
    }

    function stopRecording(): void {
        if (!recording || stopping)
            return;
        stopping = true;
        recorderProc.signal(2);
    }

    function toggleRecording(): void {
        if (recording)
            stopRecording();
        else
            startRecording("monitor");
    }

    Process {
        id: regionPickProc
        stdout: StdioCollector {
            onStreamFinished: {
                const region = text.trim();
                if (region)
                    root._launchRecorder(region, "Region (" + region.split("+")[0] + ")");
            }
        }
    }

    Process {
        id: recorderProc
        stderr: StdioCollector {
            onStreamFinished: root.recordError = text.trim().split("\n").slice(-3).join("\n")
        }
        onExited: (exitCode, exitStatus) => {
            recordTimer.stop();
            const saved = root.recordFilePath;
            const dur = root.recordElapsedText;
            const wasStopping = root.stopping;
            root.recording = false;
            root.stopping = false;
            root.recordSeconds = 0;
            if (saved && (exitCode === 0 || exitCode === 130 || wasStopping)) {
                root._finishedDuration = dur;
                finalizeProc.exec(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=codec_name", "-of", "csv=p=0", saved]);
            } else {
                Notifications.pushInternal("Screen Recorder", "Recording failed", root.recordError || "Could not start recording.");
            }
        }
    }

    property string _finishedDuration: ""
    Process {
        id: finalizeProc
        onExited: (code, status) => {
            if (code === 0)
                Notifications.pushInternal("Screen Recorder", "Recording saved (" + root._finishedDuration + ")", root.recordFilePath.replace(StateStore.homeDir, "~"));
            else
                Notifications.pushInternal("Screen Recorder", "Recording could not be finalized", root.recordError || "No playable video was produced.");
        }
    }

    Timer {
        id: recordTimer
        interval: 1000
        repeat: true
        onTriggered: root.recordSeconds += 1
    }
}
