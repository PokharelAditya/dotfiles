pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    // Active island mode on the main laptop display:
    // "bar" | "launcher" | "notifications" | "power" | "toast"
    property string mode: "bar"
    // Active tab inside App Launcher: "apps" | "terminals" | "windows"
    property string launcherTab: "apps"
    property bool locked: false
    property bool trayMenuOpen: false
    property int launcherOpenRevision: 0

    readonly property bool modalOpen: mode === "launcher" || mode === "notifications" || mode === "power"

    function openLauncher(tab = ""): void {
        if (locked)
            return;
        if (tab !== "")
            launcherTab = tab;
        if (mode === "launcher" && tab === "") {
            mode = "bar";
            return;
        }
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        launcherOpenRevision += 1;
        mode = "launcher";
    }

    function openNotifications(): void {
        if (locked)
            return;
        if (mode === "notifications") {
            mode = "bar";
            return;
        }
        mode = "notifications";
    }

    function openPower(): void {
        if (locked)
            return;
        if (mode === "power") {
            mode = "bar";
            return;
        }
        mode = "power";
    }

    function showToast(): void {
        if (locked || modalOpen)
            return;
        mode = "toast";
    }

    function closeToast(): void {
        if (mode === "toast")
            mode = "bar";
    }

    function closeOverlay(): void {
        mode = "bar";
    }

    function lockScreen(): void {
        mode = "bar";
        trayMenuOpen = false;
        locked = true;
    }

    function unlockScreen(): void {
        locked = false;
    }
}
