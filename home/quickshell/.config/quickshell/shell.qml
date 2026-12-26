//@ pragma IconTheme Papirus-Dark
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import "ui"
import "ui/bar"

ShellRoot {
    id: root

    // Strictly silent reloads: suppress Quickshell's built-in Qt reload popup/notification!
    Connections {
        target: Quickshell
        function onReloadCompleted(): void {
            Quickshell.inhibitReloadPopup();
        }
        function onReloadFailed(errorString: string): void {
            Quickshell.inhibitReloadPopup();
        }
    }

    // Main + workspace-only islands on all non-excluded screens
    Variants {
        id: bars
        model: Quickshell.screens.filter(s => !Settings.excludedOutputs.includes(s.name))

        Island {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    // Secondary displays only need a workspace pill, not dormant telemetry windows.
    readonly property var perfScreens: Quickshell.screens.filter(s => ShellState.isMainMonitor(s.name))

    Variants {
        id: leftPerfBars
        model: root.perfScreens

        PerfBarLeft {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Variants {
        id: rightPerfBars
        model: root.perfScreens

        PerfBarRight {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    LockScreen {}

    // Include the actual width/monitor checks from the bar delegates. A user
    // preference alone doesn't mean there is room to display either bar.
    Binding {
        target: PerfService
        property: "barsNeeded"
        value: leftPerfBars.instances.some(b => b.baseEnabled && b.detailLevel >= 0)
            || rightPerfBars.instances.some(b => b.baseEnabled && b.detailLevel >= 0)
    }

    Binding {
        target: MediaService
        property: "visualizerVisible"
        value: ShellState.mode === "media"
            || bars.instances.some(b => b.isMain && b.isBar && (!b.osdFocusKind || b.osdFocusKind === "media"))
    }

    // Ensure background services initialize cleanly on shell startup & suppress reload popups
    Component.onCompleted: {
        Quickshell.inhibitReloadPopup();
        void ClipboardService.loading;
        void ScreenTimeService.todayTotalSec;
        void ProfileService.available;
        void WeatherService.ready;
    }

    IpcHandler {
        target: "island"

        // === Core Bar & Performance Bars ===
        function toggle(): void {
            ShellState.toggleBars();
        }

        function systemTray(): void {
            ShellState.toggleSystemTray();
        }

        function togglePerf(): void {
            ShellState.togglePerfBars();
        }

        function setPerf(enabled: bool): void {
            ShellState.setPerfBars(enabled);
        }

        function perf(): void {
            ShellState.openPerf();
        }

        function performance(): void {
            ShellState.openPerf();
        }

        function controls(): void {
            ShellState.openControls();
        }

        function controlCenter(): void {
            ShellState.openControls();
        }

        function settings(): void {
            ShellState.openControls();
        }

        function close(): void {
            ShellState.closeOverlay();
        }

        function reload(): void {
            Quickshell.inhibitReloadPopup();
            Quickshell.reload(false);
        }

        // === Monitor Selection (Priority Persisted Across Boot) ===
        function setMonitor(name: string): string {
            return ShellState.setMainMonitor(name) ? ("Main monitor set to " + name) : ("Monitor not connected: " + name);
        }

        function cycleMonitor(): string {
            return ShellState.cycleMainMonitor();
        }

        function monitors(): string {
            return JSON.stringify({
                main: ShellState.mainMonitorName,
                connected: Quickshell.screens.map(s => s.name),
                priority: StateStore.monitorPriority
            });
        }

        // === Launcher / Power / Lock ===
        function launcher(): void {
            ShellState.openLauncher();
        }

        function launcherTab(tab: string): void {
            ShellState.openLauncher(tab);
        }

        function power(): void {
            ShellState.openPower();
        }

        function lock(): void {
            ShellState.lockScreen();
        }

        // === Notifications & DND ===
        function notifications(): void {
            ShellState.openNotifications();
        }

        function dismissToast(): void {
            Notifications.dismissToast(true);
        }

        function clearToast(): void {
            Notifications.dismissToast(true);
        }

        function clearNotifications(): void {
            Notifications.clearAll();
        }

        function dnd(): string {
            Notifications.toggleDnd();
            return Notifications.dnd ? "on" : "off";
        }

        function setDnd(enabled: bool): void {
            Notifications.setDnd(enabled);
        }

        // === Screenshot & Screen Recorder (gpu-screen-recorder) ===
        function ss(): void {
            CaptureService.takeScreenshot("region");
        }

        function screenshot(): void {
            CaptureService.takeScreenshot("monitor");
        }

        function screenshotMenu(): void {
            ShellState.openCapture("screenshot");
        }

        function capture(): void {
            ShellState.openCapture();
        }

        function record(): void {
            CaptureService.toggleRecording();
        }

        function recordMenu(): void {
            ShellState.openCapture("record");
        }

        function toggleRecord(): void {
            CaptureService.toggleRecording();
        }

        function setScreenshotOptions(save: bool, copy: bool): bool {
            if (!save && !copy) return false;
            StateStore.screenshotSave = save;
            StateStore.screenshotCopy = copy;
            StateStore.saveSoon();
            return true;
        }

        function dismissNotification(uid: int): void { Notifications.dismiss(uid); }

        // === Clipboard & Emojis ===
        function clipboard(): void {
            ShellState.openClipboard("text");
        }

        function clipboardTab(tab: string): void {
            ShellState.openClipboard(tab);
        }

        function emojis(): void {
            ShellState.openClipboard("emojis");
        }

        // === Calculator / Calendar / Weather / Media / Timer & Screen Time ===
        function calculator(): void {
            ShellState.openCalculator();
        }

        function calendar(): void {
            ShellState.openCalendar();
        }

        function weather(): void {
            ShellState.openWeather();
        }

        function media(): void {
            ShellState.openMedia();
        }

        function toggleVisualizer(): string {
            StateStore.toggleVisualizer();
            return StateStore.visualizerEnabled ? "on" : "off";
        }

        function setVisualizer(enabled: bool): void {
            StateStore.setVisualizer(enabled);
        }

        function timer(): void {
            ShellState.openTimer("timer");
        }

        function screentime(): void {
            ShellState.openTimer("screentime");
        }

        function startTimer(seconds: int): void {
            ScreenTimeService.setTimerPreset(seconds);
            ScreenTimeService.toggleTimer();
        }

        function pauseTimer(): void {
            if (ScreenTimeService.timerRunning) ScreenTimeService.toggleTimer();
        }

        function clearScreenTime(): void { ScreenTimeService.clearAllScreenTime(); }

        // === ASUS Power Profile & Keyboard Backlight ===
        function cycleProfile(): void {
            ProfileService.cycle();
        }

        function kbdBacklight(): int {
            return ProfileService.kbdLevel;
        }

        function setKbdBacklight(level: int): void {
            ProfileService.setKbdBacklight(level);
        }

        function cycleKbdBacklight(): void {
            ProfileService.cycleKbdBacklight();
        }

        // === Diagnostics ===
        function status(): string {
            return JSON.stringify({
                visible: ShellState.barsVisible,
                perfBarsVisible: ShellState.perfBarsVisible,
                mainMonitor: ShellState.mainMonitorName,
                monitorPriority: StateStore.monitorPriority,
                mode: ShellState.mode,
                launcherTab: ShellState.launcherTab,
                launcherSort: StateStore.launcherSort,
                locked: ShellState.locked,
                hyprlandLua: Hyprland.usingLua,
                focusedMonitor: Hyprland.focusedMonitor?.name ?? null,
                bars: bars.instances.map(b => b.diagnostics),
                trayItems: SystemTray.items.values.length,
                notificationsCount: Notifications.count,
                unreadNotifications: Notifications.unreadCount,
                dnd: Notifications.dnd,
                profileAvailable: ProfileService.available,
                profile: ProfileService.profile,
                profileIcon: ProfileService.icon,
                kbdAvailable: ProfileService.kbdAvailable,
                kbdLevel: ProfileService.kbdLevel,
                kbdLabel: ProfileService.kbdLabel,
                audioIcon: Desktop.audioIcon,
                isHeadphones: Desktop.isHeadphones,
                mediaPlaying: MediaService.isPlaying,
                mediaPlayers: MediaService.playerCount,
                mediaPlayerNames: MediaService.players.map(p => p.identity),
                mediaActivePlayer: MediaService.panelPlayerIdentity,
                mediaBarTitle: MediaService.trackTitle,
                mediaPanelTitle: MediaService.panelTrackTitle,
                mediaAppVolume: MediaService.hasAppVolume ? MediaService.appVolume : null,
                mediaAppMuted: MediaService.appMuted,
                visualizerEnabled: StateStore.visualizerEnabled,
                recording: CaptureService.recording,
                recorderPid: CaptureService.recorderPid,
                recordFile: CaptureService.recordFilePath,
                captureBusy: CaptureService.busy,
                toastUid: Notifications.activeToast?.uid ?? null,
                toastRevision: Notifications.toastRevision,
                stateLoaded: StateStore.loaded,
                performance: ({ active: PerfService.active, detailed: PerfService.detailed, cpuUsage: PerfService.cpuUsage, cpuTemp: PerfService.cpuTemp,
                    memory: PerfService.memUsage, dgpu: PerfService.dgpuAvailable, gpuTemp: PerfService.gpuTemp }),
                perfBars: leftPerfBars.instances.concat(rightPerfBars.instances).map(b => ({
                    output: b.screen?.name, visible: b.visible, detail: b.detailLevel, available: b.availableWidth,
                    contentWidth: b.measuredContentWidth, motionProgress: b.motionProgress,
                    opacity: b.pillOpacity, x: b.pillX
                })),
                screenshotSave: StateStore.screenshotSave,
                screenshotCopy: StateStore.screenshotCopy,
                weatherReady: WeatherService.ready,
                weatherLocation: WeatherService.locationName,
                screenTimeTodaySec: ScreenTimeService.todayTotalSec,
                timerRunning: ScreenTimeService.timerRunning,
                timerRemaining: ScreenTimeService.timerRemainingSec,
                batteryPercent: Desktop.batteryPresent ? Desktop.batteryPercent : null,
                batteryState: Desktop.pluggedFull ? "ac" : Desktop.charging ? "charging" : "discharging",
                batteryDischarging: Desktop.discharging,
                batteryBarText: Desktop.discharging ? (Desktop.batteryPercent + "%") : "",
                batteryAcOnline: Desktop._sysAcOnline,
                batteryRawStatus: Desktop._sysBatStatus,
                batteryIcon: Desktop.batteryIcon,
                batteryHealth: Desktop.batteryHealthPercent,
                batteryTooltip: Desktop.batteryTooltip,
                brightness: Desktop.brightnessReady ? Desktop.brightness : null,
                volume: Desktop.audioReady ? Desktop.volume : null,
                muted: Desktop.muted
            });
        }
    }
}
