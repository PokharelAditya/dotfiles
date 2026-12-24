pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import ".."

Singleton {
    id: root
    readonly property string dataPath: StateStore.stateDir + "/screentime.json"
    readonly property string activityPath: StateStore.stateDir + "/timers.json"
    property var dailyMap: ({})
    property string currentApp: ""
    property real _lastStampMs: Date.now()
    property bool _loaded: false
    property bool _activityLoaded: false
    property bool _tracking: true
    property int statsRevision: 0
    property real nowMs: Date.now()
    readonly property bool statsVisible: ShellState.mode === "timer" && ShellState.timerTab === "screentime"

    function dateKey(date: date): string { return Qt.formatDateTime(date, "yyyy-MM-dd"); }
    function _todayKey(offsetDays = 0): string {
        const d = new Date();
        d.setDate(d.getDate() + offsetDays);
        return dateKey(d);
    }
    function _commitElapsed(): void {
        const end = Date.now();
        let start = _lastStampMs;
        _lastStampMs = end;
        if (!_loaded || !_tracking || !currentApp || end <= start || end - start > 180000) return;
        const next = Object.assign({}, dailyMap);
        while (start < end) {
            const date = new Date(start);
            const midnight = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).getTime();
            const stop = Math.min(end, midnight);
            const key = dateKey(date);
            const day = Object.assign({}, next[key] || {});
            day[currentApp] = (Number(day[currentApp]) || 0) + (stop - start) / 1000;
            next[key] = day;
            start = stop;
        }
        dailyMap = next;
        statsRevision += 1;
        if (!saveTimer.running) saveTimer.start();
    }
    function updateTracking(): void {
        _commitElapsed();
        _tracking = !ShellState.locked && !idleMonitor.isIdle && !ProfileService.sleeping;
        _lastStampMs = Date.now();
        if (!_tracking) {
            _saveNow();
            saveActivity();
        }
    }
    function _saveNow(): void {
        if (_loaded) StateStore.writeJson(dataPath, JSON.stringify(dailyMap));
    }
    function clearToday(): void {
        const next = Object.assign({}, dailyMap);
        delete next[_todayKey()];
        dailyMap = next;
        _lastStampMs = Date.now();
        statsRevision += 1;
        _saveNow();
    }
    function clearAllScreenTime(): void {
        dailyMap = ({});
        _lastStampMs = Date.now();
        statsRevision += 1;
        _saveNow();
    }
    function formatDuration(totalSec: real): string {
        const seconds = Math.max(0, Math.floor(totalSec));
        const hours = Math.floor(seconds / 3600), minutes = Math.floor(seconds % 3600 / 60);
        return hours ? hours + "h " + minutes + "m" : minutes ? minutes + "m " + (seconds % 60) + "s" : seconds + "s";
    }
    function dayTotal(key: string): real {
        let sum = 0;
        const apps = dailyMap[key] || {};
        for (const app in apps) sum += Number(apps[app]) || 0;
        return sum;
    }
    function appsForPeriod(period: string): var {
        const sums = {};
        const days = period === "month" ? 30 : period === "week" ? 7 : 1;
        for (let offset = 0; offset < days; offset++) {
            const day = dailyMap[_todayKey(-offset)] || {};
            for (const app in day) sums[app] = (sums[app] || 0) + Number(day[app]);
        }
        return Object.keys(sums).map(app => ({ app: app, seconds: sums[app] })).sort((a, b) => b.seconds - a.seconds);
    }
    readonly property int todayTotalSec: { void statsRevision; return Math.floor(dayTotal(_todayKey())); }
    readonly property var last7Days: {
        if (!statsVisible) return [];
        void statsRevision;
        const result = [];
        for (let offset = -6; offset <= 0; offset++) {
            const date = new Date();
            date.setDate(date.getDate() + offset);
            const key = dateKey(date);
            result.push({ key: key, label: Qt.formatDateTime(date, "ddd"), seconds: dayTotal(key) });
        }
        return result;
    }
    readonly property int weeklyTotalSec: last7Days.reduce((sum, day) => sum + day.seconds, 0)
    readonly property int weeklyAvgSec: Math.round(weeklyTotalSec / 7)
    readonly property int monthlyTotalSec: {
        if (!statsVisible) return 0;
        void statsRevision;
        let total = 0;
        for (let offset = 0; offset < 30; offset++) total += dayTotal(_todayKey(-offset));
        return Math.floor(total);
    }
    readonly property int monthlyAvgSec: Math.round(monthlyTotalSec / 30)

    IdleMonitor {
        id: idleMonitor
        timeout: 180000
        respectInhibitors: true
        onIsIdleChanged: root.updateTracking()
    }
    Connections {
        target: ProfileService
        function onSleepingChanged(): void { root.updateTracking(); }
    }
    Connections {
        target: ShellState
        function onLockedChanged(): void { root.updateTracking(); }
        function onModeChanged(): void {
            if (ShellState.mode === "timer" || ShellState.mode === "controls")
                root.tick();
            if (ShellState.mode === "timer")
                root._commitElapsed();
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event: HyprlandEvent): void {
            if (event.name !== "activewindow") return;
            const comma = event.data.indexOf(",");
            const app = (comma >= 0 ? event.data.slice(0, comma) : event.data).trim();
            if (app === root.currentApp) return;
            root._commitElapsed();
            root.currentApp = app;
        }
    }
    Process {
        command: ["hyprctl", "-j", "activewindow"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.currentApp = JSON.parse(text).class || ""; } catch (e) {}
                root._lastStampMs = Date.now();
            }
        }
    }
    Timer {
        interval: 60000
        repeat: true
        running: root._tracking && root.currentApp !== ""
        onTriggered: root._commitElapsed()
    }
    FileView {
        path: StateStore.dirsReady ? root.dataPath : ""
        printErrors: false
        onLoaded: {
            if (root._loaded) return;
            try { root.dailyMap = JSON.parse(text()); } catch (e) {}
            root._loaded = true;
            root._lastStampMs = Date.now();
            root.statsRevision += 1;
        }
        onLoadFailed: { if (StateStore.dirsReady) root._loaded = true; }
    }
    Timer { id: saveTimer; interval: 15000; onTriggered: root._saveNow() }
    Component.onDestruction: {
        _commitElapsed();
        saveTimer.stop();
        _saveNow();
    }

    // Absolute deadlines retain countdowns across sleep, reloads and reboots.
    property int timerTotalSec: StateStore.timerDurationSec
    property int timerRemainingSec: StateStore.timerDurationSec
    property bool timerRunning: false
    property real timerDeadlineMs: 0
    property bool stopwatchRunning: false
    property real stopwatchBaseMs: 0
    property real stopwatchStartedMs: 0
    property var stopwatchLaps: []
    readonly property int stopwatchDecis: Math.floor((stopwatchBaseMs + (stopwatchRunning ? nowMs - stopwatchStartedMs : 0)) / 100)
    readonly property string timerText: {
        const seconds = Math.max(0, timerRemainingSec);
        const hours = Math.floor(seconds / 3600), minutes = Math.floor(seconds % 3600 / 60), secs = seconds % 60;
        const pad = n => String(n).padStart(2, "0");
        return hours ? hours + ":" + pad(minutes) + ":" + pad(secs) : pad(minutes) + ":" + pad(secs);
    }
    readonly property string stopwatchText: {
        const seconds = Math.floor(stopwatchDecis / 10);
        return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0") + "." + (stopwatchDecis % 10);
    }
    function saveActivity(): void {
        if (!_activityLoaded) return;
        StateStore.writeJson(activityPath, JSON.stringify({ timerTotalSec: timerTotalSec, timerRemainingSec: timerRemainingSec,
            timerRunning: timerRunning, timerDeadlineMs: timerDeadlineMs, stopwatchRunning: stopwatchRunning,
            stopwatchBaseMs: stopwatchBaseMs, stopwatchStartedMs: stopwatchStartedMs, stopwatchLaps: stopwatchLaps }));
    }
    function tick(): void {
        nowMs = Date.now();
        if (!timerRunning) return;
        timerRemainingSec = Math.max(0, Math.ceil((timerDeadlineMs - nowMs) / 1000));
        if (timerRemainingSec === 0) {
            timerRunning = false;
            saveActivity();
            Notifications.pushInternal("Timer", "Time's up!", formatDuration(timerTotalSec) + " countdown finished.", "", 8000);
        }
    }
    function setTimerPreset(seconds: int): void {
        timerRunning = false;
        timerTotalSec = Math.max(1, Math.min(86400, seconds));
        timerRemainingSec = timerTotalSec;
        StateStore.timerDurationSec = timerTotalSec;
        StateStore.saveSoon();
        saveActivity();
    }
    function toggleTimer(): void {
        tick();
        if (timerRunning) timerRunning = false;
        else {
            if (timerRemainingSec <= 0) timerRemainingSec = timerTotalSec;
            timerDeadlineMs = Date.now() + timerRemainingSec * 1000;
            timerRunning = true;
        }
        saveActivity();
    }
    function resetTimer(): void { timerRunning = false; timerRemainingSec = timerTotalSec; saveActivity(); }
    function toggleStopwatch(): void {
        nowMs = Date.now();
        if (stopwatchRunning) stopwatchBaseMs += nowMs - stopwatchStartedMs;
        else stopwatchStartedMs = nowMs;
        stopwatchRunning = !stopwatchRunning;
        saveActivity();
    }
    function lapStopwatch(): void {
        nowMs = Date.now();
        if (stopwatchDecis === 0) return;
        stopwatchLaps = [{ index: stopwatchLaps.length + 1, time: stopwatchText }].concat(stopwatchLaps);
        saveActivity();
    }
    function resetStopwatch(): void { stopwatchRunning = false; stopwatchBaseMs = 0; stopwatchLaps = []; saveActivity(); }
    Timer {
        interval: 1000
        repeat: true
        running: root.timerRunning
        onTriggered: root.tick()
    }
    FileView {
        path: StateStore.dirsReady ? root.activityPath : ""
        printErrors: false
        onLoaded: {
            if (root._activityLoaded) return;
            try {
                const data = JSON.parse(text());
                root.timerTotalSec = Number(data.timerTotalSec) || StateStore.timerDurationSec;
                root.timerRemainingSec = Number(data.timerRemainingSec) || 0;
                root.timerDeadlineMs = Number(data.timerDeadlineMs) || 0;
                root.timerRunning = !!data.timerRunning;
                root.stopwatchBaseMs = Number(data.stopwatchBaseMs) || 0;
                root.stopwatchStartedMs = Number(data.stopwatchStartedMs) || Date.now();
                root.stopwatchRunning = !!data.stopwatchRunning;
                root.stopwatchLaps = data.stopwatchLaps || [];
            } catch (e) {}
            root._activityLoaded = true;
            root.tick();
        }
        onLoadFailed: { if (StateStore.dirsReady) root._activityLoaded = true; }
    }
}
