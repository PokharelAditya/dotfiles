pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Persistent runtime & private state stored OUTSIDE ~/.config/quickshell
// under $XDG_STATE_HOME/quickshell (~/.local/state/quickshell) so backups of
// ~/.config/quickshell never include private history, clipboard, or screenshots.
Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/adityaarch"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")) + "/quickshell"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (homeDir + "/.cache")) + "/quickshell"
    readonly property string statePath: stateDir + "/state.json"

    property bool loaded: false
    property bool dirsReady: false
    property var _writers: ({})

    // Persisted preferences & state
    property var monitorPriority: ["eDP-2", "eDP-1"]
    property bool visualizerEnabled: true
    property bool screenshotSave: true
    property bool screenshotCopy: true
    property bool recordAudioOutput: true
    property bool recordAudioInput: false
    property int recordFps: 60
    property string recordQuality: "very_high"
    property bool dnd: false
    property string weatherCity: ""
    property var recentEmojis: []
    property string calcExpression: ""
    property string calcLastAnswer: "0"
    property var calcHistory: []
    property int timerDurationSec: 300

    function _ensureStateDir(): void {
        mkdirProc.exec(["sh", "-c", "umask 077; mkdir -p -- \"$1\" \"$2/clip-thumbs\"; chmod 700 -- \"$1\" \"$2\"", "_", stateDir, cacheDir]);
    }

    function _loadFromText(raw: string): void {
        if (loaded) return;
        if (raw && raw.trim() !== "") {
            try {
                const d = JSON.parse(raw);
                if (Array.isArray(d.monitorPriority) && d.monitorPriority.length > 0)
                    monitorPriority = d.monitorPriority;
                if (typeof d.visualizerEnabled === "boolean")
                    visualizerEnabled = d.visualizerEnabled;
                if (typeof d.screenshotSave === "boolean")
                    screenshotSave = d.screenshotSave;
                if (typeof d.screenshotCopy === "boolean")
                    screenshotCopy = d.screenshotCopy;
                if (!screenshotSave && !screenshotCopy)
                    screenshotCopy = true;
                if (typeof d.recordAudioOutput === "boolean")
                    recordAudioOutput = d.recordAudioOutput;
                if (typeof d.recordAudioInput === "boolean")
                    recordAudioInput = d.recordAudioInput;
                if (typeof d.recordFps === "number" && d.recordFps >= 15)
                    recordFps = d.recordFps;
                if (typeof d.recordQuality === "string" && d.recordQuality.length > 0)
                    recordQuality = d.recordQuality;
                if (typeof d.dnd === "boolean")
                    dnd = d.dnd;
                if (typeof d.weatherCity === "string")
                    weatherCity = d.weatherCity;
                if (Array.isArray(d.recentEmojis))
                    recentEmojis = d.recentEmojis;
                if (typeof d.calcExpression === "string")
                    calcExpression = d.calcExpression;
                if (typeof d.calcLastAnswer === "string")
                    calcLastAnswer = d.calcLastAnswer;
                if (Array.isArray(d.calcHistory))
                    calcHistory = d.calcHistory;
                if (typeof d.timerDurationSec === "number" && d.timerDurationSec > 0)
                    timerDurationSec = d.timerDurationSec;
            } catch (e) {
                console.warn("StateStore: failed to parse state.json:", e);
            }
        }
        loaded = true;
    }

    function saveSoon(): void {
        if (!loaded)
            return;
        saveDebounce.restart();
    }

    function saveNow(): void {
        if (!loaded)
            return;
        const payload = JSON.stringify({
            monitorPriority: monitorPriority,
            visualizerEnabled: visualizerEnabled,
            screenshotSave: screenshotSave,
            screenshotCopy: screenshotCopy,
            recordAudioOutput: recordAudioOutput,
            recordAudioInput: recordAudioInput,
            recordFps: recordFps,
            recordQuality: recordQuality,
            dnd: dnd,
            weatherCity: weatherCity,
            recentEmojis: recentEmojis,
            calcExpression: calcExpression,
            calcLastAnswer: calcLastAnswer,
            calcHistory: calcHistory,
            timerDurationSec: timerDurationSec
        }, null, 2);
        writeJson(statePath, payload);
    }

    function writeJson(targetPath: string, payload: string): void {
        // Atomic native writes: private histories never enter process arguments.
        if (!_writers[targetPath])
            _writers[targetPath] = writerComponent.createObject(root, { path: targetPath });
        _writers[targetPath].setText(payload);
    }

    // Monitor priority helpers
    function promoteMonitor(name: string): void {
        if (!name || name.length === 0)
            return;
        const next = [name].concat(monitorPriority.filter(m => m !== name));
        monitorPriority = next;
        saveSoon();
    }

    // Screenshot toggle invariant: at least ONE of Save or Copy MUST stay enabled!
    function toggleScreenshotSave(): void {
        if (screenshotSave && !screenshotCopy)
            return;
        screenshotSave = !screenshotSave;
        saveSoon();
    }

    function toggleScreenshotCopy(): void {
        if (screenshotCopy && !screenshotSave)
            return;
        screenshotCopy = !screenshotCopy;
        saveSoon();
    }

    function setVisualizer(enabled: bool): void {
        if (visualizerEnabled === enabled)
            return;
        visualizerEnabled = enabled;
        saveSoon();
    }

    function toggleVisualizer(): void {
        visualizerEnabled = !visualizerEnabled;
        saveSoon();
    }

    function addRecentEmoji(emoji: string): void {
        if (!emoji)
            return;
        recentEmojis = [emoji].concat(recentEmojis.filter(e => e !== emoji));
        saveSoon();
    }

    function clearRecentEmojis(): void {
        recentEmojis = [];
        saveSoon();
    }

    function pushCalcHistory(expr: string, result: string): void {
        calcLastAnswer = result;
        calcHistory = [{ expr: expr, result: result }].concat(calcHistory);
        saveSoon();
    }

    function clearCalcHistory(): void {
        calcHistory = [];
        calcExpression = "";
        calcLastAnswer = "0";
        saveSoon();
    }

    Component.onCompleted: _ensureStateDir()

    Component {
        id: writerComponent
        FileView { printErrors: false; atomicWrites: true }
    }

    Process {
        id: mkdirProc
        onExited: root.dirsReady = true
    }

    FileView {
        id: stateFile
        path: root.dirsReady ? root.statePath : ""
        printErrors: false
        onLoaded: root._loadFromText(text())
        onLoadFailed: { if (root.dirsReady) root.loaded = true; }
    }

    Timer {
        id: saveDebounce
        interval: 250
        onTriggered: root.saveNow()
    }
}
