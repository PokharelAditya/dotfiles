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
            visible: root.barsVisible
        }
    }

    IpcHandler {
        target: "island"

        function toggle(): void {
            root.barsVisible = !root.barsVisible;
        }

        function reload(): void {
            Quickshell.reload(false);
        }

        function status(): string {
            return JSON.stringify({
                visible: root.barsVisible,
                hyprlandLua: Hyprland.usingLua,
                bars: bars.instances.map(b => b.diagnostics),
                trayItems: SystemTray.items.values.length,
                batteryPercent: Desktop.batteryPresent ? Desktop.batteryPercent : null,
                brightness: Desktop.brightnessReady ? Desktop.brightness : null,
                audioReady: Desktop.audioReady,
                micReady: Desktop.micReady
            });
        }
    }
}
