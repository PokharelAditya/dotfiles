pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import "components"

ShellRoot {
    id: root

    property bool barsVisible: true

    Variants {
        id: bars
        model: Quickshell.screens.filter(s => !Settings.excludedOutputs.includes(s.name))

        Island {
            required property ShellScreen modelData
            screen: modelData
            visible: root.barsVisible && !ShellState.locked
        }
    }

    LockScreen {}

    IpcHandler {
        target: "island"

        function launcher(): void {
            ShellState.openLauncher();
        }

        function launcherTab(tab: string): void {
            ShellState.openLauncher(tab);
        }

        function notifications(): void {
            ShellState.openNotifications();
        }

        function power(): void {
            ShellState.openPower();
        }

        function lock(): void {
            ShellState.lockScreen();
        }

        function close(): void {
            ShellState.closeOverlay();
        }

        function toggle(): void {
            root.barsVisible = !root.barsVisible;
        }

        function reload(): void {
            Quickshell.reload(false);
        }

        function status(): string {
            return JSON.stringify({
                visible: root.barsVisible,
                mode: ShellState.mode,
                launcherTab: ShellState.launcherTab,
                locked: ShellState.locked,
                hyprlandLua: Hyprland.usingLua,
                focusedMonitor: Hyprland.focusedMonitor?.name ?? null,
                bars: bars.instances.map(b => b.diagnostics),
                trayItems: SystemTray.items.values.length,
                notificationsCount: Notifications.count,
                unreadNotifications: Notifications.unreadCount,
                dnd: Notifications.dnd,
                batteryPercent: Desktop.batteryPresent ? Desktop.batteryPercent : null,
                batteryState: Desktop.charging ? "charging" : Desktop.discharging ? "discharging" : "plugged_full",
                brightness: Desktop.brightnessReady ? Desktop.brightness : null,
                volume: Desktop.audioReady ? Desktop.volume : null,
                muted: Desktop.muted,
                audioReady: Desktop.audioReady,
                micReady: Desktop.micReady
            });
        }
    }
}
