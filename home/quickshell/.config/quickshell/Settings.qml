pragma Singleton

import Quickshell

Singleton {
    // Monitor classification (matches Waybar's configLaptop)
    readonly property list<string> laptopOutputs: ["eDP-1", "eDP-2"]
    readonly property list<string> excludedOutputs: []
    readonly property bool showSpecialWorkspaces: true

    // Slim island bar geometry
    readonly property int topMargin: 8
    readonly property int bottomGap: 6
    readonly property int barHeight: 36
    readonly property int barReservedHeight: topMargin + barHeight + bottomGap
    readonly property int islandPaddingX: 10
    readonly property int sectionGap: 10
    readonly property int edgeMargin: 12

    // Waybar-inspired workspaces
    readonly property int workspaceHeight: 24
    readonly property int workspaceMinWidth: 26
    readonly property int workspaceActiveMinWidth: 46
    readonly property int workspaceGap: 5
    readonly property int workspaceMaxWidth: 480

    // Tray & typography
    readonly property int trayIconSize: 17
    readonly property int trayButtonSize: 26
    readonly property int fontSize: 13
    readonly property int smallFontSize: 11
    readonly property int iconSize: 15

    // Expanded island dimensions
    readonly property int launcherWidth: 640
    readonly property int launcherHeight: 490
    readonly property int notificationToastWidth: 420
    readonly property int notificationHistoryWidth: 460
    readonly property int notificationHistoryMaxHeight: 500
    readonly property int powerMenuWidth: 530
    readonly property int powerMenuHeight: 132

    // Timings (ms)
    readonly property int animationDuration: 240
    readonly property int fastAnimationDuration: 140
    readonly property int osdHoldMs: 1800
    readonly property int trayHoverCloseMs: 320
    readonly property int notificationTimeoutMs: 5000
    readonly property int tooltipDelay: 550

    // Formats & system controls
    readonly property string timeFormat: "h:mm AP"
    readonly property string dateFormat: "ddd, d MMM"
    readonly property int volumeStep: 2
    readonly property int brightnessStep: 5
    readonly property int criticalBattery: 20

    readonly property list<string> audioMixerCommand: ["pavucontrol"]
    readonly property list<string> terminalCommand: ["kitty"]
    readonly property list<string> logoutCommand: ["hyprshutdown"]
    readonly property list<string> hibernateCommand: ["systemctl", "hibernate"]
    readonly property list<string> rebootCommand: ["systemctl", "reboot"]
    readonly property list<string> poweroffCommand: ["systemctl", "poweroff"]
    readonly property string pamConfig: "hyprlock"

    function isLaptop(output: string): bool {
        return laptopOutputs.includes(output);
    }
}
