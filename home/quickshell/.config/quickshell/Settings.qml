pragma Singleton

import Quickshell

Singleton {
    // Both names are present in Waybar's configLaptop.
    readonly property list<string> laptopOutputs: ["eDP-1", "eDP-2"]
    // An empty list includes every connected external output, including hotplug.
    readonly property list<string> excludedOutputs: []
    readonly property bool showSpecialWorkspaces: true
    readonly property bool showBattery: true
    readonly property bool showBrightness: true
    readonly property bool showAudio: true
    readonly property bool showMicrophone: true
    readonly property bool showTray: true

    readonly property int topMargin: 8
    readonly property int bottomGap: 8
    readonly property int islandHeight: 44
    readonly property int islandPadding: 14
    readonly property int sectionGap: 18
    readonly property int laptopMinWidth: 900
    readonly property real maxWidthFraction: 0.96
    readonly property int workspaceHeight: 32
    readonly property int workspaceWidth: 32
    readonly property int workspaceGap: 4
    readonly property int workspaceMaxWidth: 480
    readonly property int trayIconSize: 20
    readonly property int trayButtonSize: 30
    readonly property int trayMaxWidth: 360
    readonly property int fontSize: 12
    readonly property int iconSize: 16
    readonly property int animationDuration: 220
    readonly property int fastAnimationDuration: 130
    readonly property int tooltipDelay: 600

    readonly property string timeFormat: "hh : mm AP"
    readonly property string dateFormat: "ddd, dd MMM"
    readonly property int volumeStep: 1
    readonly property int brightnessStep: 5
    readonly property int criticalBattery: 20
    readonly property list<string> audioMixerCommand: ["pavucontrol"]

    function isLaptop(output: string): bool {
        return laptopOutputs.includes(output);
    }
}
