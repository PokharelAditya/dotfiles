pragma Singleton

import Quickshell

Singleton {
    // Fallback monitor order (overridden by persisted StateStore.monitorPriority)
    readonly property list<string> laptopOutputs: ["eDP-2", "eDP-1"]
    readonly property list<string> excludedOutputs: []
    readonly property bool showSpecialWorkspaces: true

    // Slim island bar geometry — matched to Hyprland gaps_out (10px) so top gap,
    // bottom gap to tiled windows, and left/right screen edge gaps are all identical (10px)!
    readonly property int topMargin: 10
    readonly property int bottomGap: 0
    readonly property int barHeight: 36
    readonly property int barExclusiveHeight: topMargin + barHeight
    readonly property int barReservedHeight: topMargin + barHeight + 6
    readonly property int islandPaddingX: 10
    readonly property int sectionGap: 10
    readonly property int edgeMargin: 10
    readonly property int perfBarGap: 10

    // Workspaces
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
    readonly property int launcherHeight: 500
    readonly property int notificationToastWidth: 420
    readonly property int notificationHistoryWidth: 460
    readonly property int notificationHistoryMaxHeight: 500
    readonly property int powerMenuWidth: 530
    readonly property int powerMenuHeight: 132
    readonly property int captureWidth: 520
    readonly property int captureHeight: 258
    readonly property int clipboardWidth: 560
    readonly property int clipboardHeight: 460
    readonly property int calculatorWidth: 380
    readonly property int calculatorHeight: 450
    readonly property int mediaWidth: 470
    readonly property int mediaHeight: 260
    readonly property int calendarWidth: 500
    readonly property int calendarHeight: 420
    readonly property int weatherWidth: 460
    readonly property int weatherHeight: 396
    readonly property int timerWidth: 490
    readonly property int timerHeight: 500
    readonly property int perfPanelWidth: 620
    readonly property int perfPanelHeight: 420
    readonly property int controlCenterWidth: 470
    readonly property int controlCenterHeight: 396

    // Timings (ms) — natural, silky, unhurried motion
    readonly property int animationDuration: 300
    readonly property int fastAnimationDuration: 165
    readonly property int panelOpenDuration: 320
    readonly property int panelCloseDuration: 240
    readonly property int osdHoldMs: 1850
    readonly property int trayHoverCloseMs: 340
    readonly property int notificationTimeoutMs: 5000
    readonly property int tooltipDelay: 420

    // Formats & system controls
    readonly property string timeFormat: "h:mm AP"
    readonly property string dateFormat: "ddd, d MMM"
    readonly property int volumeStep: 5
    readonly property int volumeTouchpadStep: 1
    readonly property int brightnessStep: 10
    readonly property int brightnessTouchpadStep: 1
    readonly property int criticalBattery: 20

    // Directories (outside ~/.config/quickshell!)
    readonly property string picturesDir: (Quickshell.env("HOME") || "/home/adityaarch") + "/Pictures"
    readonly property string videosDir: (Quickshell.env("HOME") || "/home/adityaarch") + "/Videos"

    readonly property list<string> audioMixerCommand: ["pavucontrol"]
    readonly property list<string> rogControlCommand: ["rog-control-center"]
    readonly property list<string> terminalCommand: ["kitty"]
    readonly property list<string> logoutCommand: ["hyprshutdown"]
    readonly property list<string> hibernateCommand: ["systemctl", "hibernate"]
    readonly property list<string> rebootCommand: ["systemctl", "reboot"]
    readonly property list<string> poweroffCommand: ["systemctl", "poweroff"]
    readonly property string pamConfig: "login"

    function isLaptop(output: string): bool {
        return laptopOutputs.includes(output);
    }
}
