pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import ".."

// Screenshot & Screen Recording manager backed by gpu-screen-recorder.
Singleton {
    id: root

    property bool busy: false
    property int screenshotDelaySec: 0 // 0 | 3 | 5 seconds delay before capture
    property bool recording: false
    property int recordSeconds: 0
    property string recordFilePath: ""
    property string recordTargetLabel: ""
    property bool stopping: false
    readonly property int recorderPid: recorderProc.processId || 0
    property string recordError: ""

    readonly property string captureScript: Qt.resolvedUrl("../scripts/capture.py").toString().replace(/^file:\/\//, "")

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

    function takeScreenshot(mode: string): void {
        if (busy || ShellState.locked)
            return;
        busy = true;
        busyWatchdog.restart();
        const wasOpen = ShellState.mode !== "bar";
        Notifications.dismissToast();
        if (wasOpen)
            ShellState.closeOverlay();

        const saveFlag = StateStore.screenshotSave ? "1" : "0";
        const copyFlag = StateStore.screenshotCopy ? "1" : "0";
        const mon = Hyprland.focusedMonitor?.name || ShellState.mainMonitorName || "";
        pendingShotArgs = ["python3", captureScript, mode, saveFlag, copyFlag, mon];
        // Wait until modal collapse & Exclusive focus release have finished (+ optional user delay)
        const baseWait = wasOpen ? 300 : 15;
        shotDelayTimer.interval = baseWait + screenshotDelaySec * 1000;
        shotDelayTimer.restart();
    }

    property var pendingShotArgs: []

    Timer {
        id: shotDelayTimer
        interval: 15
        onTriggered: {
            if (root.pendingShotArgs.length > 0)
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

    // === SCREEN RECORDING (gpu-screen-recorder) ===
    function startRecording(mode: string): void {
        if (recording || busy || ShellState.locked)
            return;
        const wasOpen = ShellState.mode !== "bar";
        if (wasOpen)
            ShellState.closeOverlay();

        if (mode === "region") {
            regionPickProc.exec(["sh", "-c", "pkill -x slurp 2>/dev/null || true; sleep 0.28 && slurp -f '%wx%h+%x+%y' < /dev/null"]);
            return;
        }
        const mon = Hyprland.focusedMonitor?.name || ShellState.mainMonitorName || "eDP-2";
        pendingRecordTarget = mon;
        recordStartTimer.interval = wasOpen ? 280 : 20;
        recordStartTimer.restart();
    }

    property string pendingRecordTarget: ""
    Timer {
        id: recordStartTimer
        interval: 280
        onTriggered: root._launchRecorder(root.pendingRecordTarget, root.pendingRecordTarget)
    }

    function _launchRecorder(target: string, label: string): void {
        const now = new Date();
        const pad = n => (n < 10 ? "0" : "") + n;
        const ts = now.getFullYear() + "-" + pad(now.getMonth() + 1) + "-" + pad(now.getDate())
            + "-" + pad(now.getHours()) + "-" + pad(now.getMinutes()) + "-" + pad(now.getSeconds());
        const outPath = Settings.videosDir + "/recording-" + ts + ".mp4";

        const args = [
            "sh", "-c",
            "mkdir -p \"$1\" && shift && exec gpu-screen-recorder \"$@\"",
            "_", Settings.videosDir,
            "-w", target,
            "-f", String(StateStore.recordFps),
            "-q", StateStore.recordQuality,
            "-c", "mp4",
            "-o", outPath
        ];
        if (StateStore.recordAudioOutput)
            args.push("-a", "default_output");
        if (StateStore.recordAudioInput)
            args.push("-a", "default_input");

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
