pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

Rectangle {
    id: root

    required property string outputName
    property real maxWidth: Settings.workspaceMaxWidth

    readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === outputName) ?? null
    // Strictly one active workspace across ALL monitors: only highlight on the
    // currently focused monitor!
    readonly property bool isFocusedMonitor: Hyprland.focusedMonitor?.name === outputName
    readonly property string activeSpecial: monitor?.lastIpcObject.specialWorkspace?.name ?? ""

    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.monitor?.name === outputName && (Settings.showSpecialWorkspaces || !w.name.startsWith("special:"))).sort((a, b) => {
        const specialA = a.name.startsWith("special:");
        const specialB = b.name.startsWith("special:");
        if (specialA !== specialB)
            return specialA ? 1 : -1;
        return specialA ? a.name.localeCompare(b.name) : a.id - b.id;
    })

    readonly property int selectedIndex: {
        if (!isFocusedMonitor)
            return -1;
        if (activeSpecial !== "")
            return workspaces.findIndex(w => w.name === activeSpecial);
        return workspaces.findIndex(w => w.focused || w.active);
    }

    readonly property var selectedButton: selectedIndex >= 0 ? buttons.itemAt(selectedIndex) : null
    readonly property var addresses: workspaces.map(w => w.address)
    property real wheelRemainder: 0

    implicitWidth: Math.min(maxWidth, row.implicitWidth + 8)
    implicitHeight: Settings.workspaceHeight + 4
    color: Theme.workspaceContainer
    radius: height / 2

    function focusOutput(): void {
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ monitor = " + JSON.stringify(outputName) + " })");
        else
            Hyprland.dispatch("focusmonitor " + outputName);
    }

    function activate(workspace: HyprlandWorkspace): void {
        focusOutput();
        if (workspace.name.startsWith("special:")) {
            const name = workspace.name.slice(8);
            if (Hyprland.usingLua)
                Hyprland.dispatch("hl.dsp.workspace.toggle_special(" + JSON.stringify(name) + ")");
            else
                Hyprland.dispatch("togglespecialworkspace " + name);
        } else {
            workspace.activate();
        }
    }

    function scroll(steps: int): void {
        focusOutput();
        const target = "r" + (steps > 0 ? "-" : "+") + Math.abs(steps);
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + JSON.stringify(target) + " })");
        else
            Hyprland.dispatch("workspace " + target);
    }

    function ensureVisible(): void {
        if (!selectedButton)
            return;
        const x = selectedButton.x;
        const right = x + selectedButton.width;
        if (x < view.contentX)
            view.contentX = x;
        else if (right > view.contentX + view.width)
            view.contentX = right - view.width;
        view.contentX = Math.max(0, Math.min(view.contentX, Math.max(0, view.contentWidth - view.width)));
    }

    onSelectedButtonChanged: Qt.callLater(ensureVisible)
    onWidthChanged: Qt.callLater(ensureVisible)

    Connections {
        target: Hyprland
        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "activespecial" || event.name === "activespecialv2" || event.name === "focusedmon" || event.name === "focusedmonv2")
                Hyprland.refreshMonitors();
        }
    }

    Flickable {
        id: view
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        contentWidth: row.implicitWidth
        contentHeight: height
        clip: true
        interactive: contentWidth > width
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: row
            height: view.height
            spacing: Settings.workspaceGap
            onImplicitWidthChanged: Qt.callLater(root.ensureVisible)

            Repeater {
                id: buttons
                model: ScriptModel { values: root.workspaces }

                // Waybar-inspired pill button: compact & muted when inactive,
                // smoothly widens & lights up when focused!
                Rectangle {
                    id: button
                    required property HyprlandWorkspace modelData
                    required property int index

                    readonly property bool special: modelData.name.startsWith("special:")
                    readonly property bool selected: index === root.selectedIndex
                    readonly property int windowCount: modelData.toplevels.values.length
                    readonly property string label: special ? (modelData.name.slice(8) || "▧") : modelData.name

                    width: selected
                        ? Math.max(Settings.workspaceActiveMinWidth, Math.min(120, labelText.implicitWidth + 24))
                        : Math.max(Settings.workspaceMinWidth, Math.min(96, labelText.implicitWidth + 14))
                    height: view.height
                    radius: height / 2
                    color: selected
                        ? Theme.workspaceActive
                        : modelData.urgent
                            ? Theme.workspaceUrgent
                            : mouse.containsMouse
                                ? (special ? Theme.workspaceSpecialHover : Theme.workspaceInactiveHover)
                                : (special ? Theme.workspaceSpecial : Theme.workspaceInactive)
                    scale: mouse.pressed ? Theme.pressedScale : 1

                    Behavior on width {
                        NumberAnimation {
                            duration: Settings.animationDuration
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Settings.animationDuration }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Settings.fastAnimationDuration }
                    }

                    Text {
                        id: labelText
                        anchors.centerIn: parent
                        width: Math.min(92, implicitWidth)
                        text: button.label
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        color: button.selected
                            ? Theme.workspaceActiveText
                            : button.modelData.urgent
                                ? Theme.critical
                                : mouse.containsMouse
                                    ? Theme.foreground
                                    : Theme.workspaceInactiveText
                        font.family: button.special ? Theme.iconFont : Theme.fontFamily
                        font.pixelSize: button.special ? Settings.iconSize - 1 : Settings.fontSize
                        font.weight: button.selected ? Font.Bold : Font.DemiBold

                        Behavior on color {
                            ColorAnimation { duration: Settings.fastAnimationDuration }
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        width: Math.min(10, 2 + button.windowCount * 2)
                        height: 2
                        radius: 1
                        visible: !button.selected && button.windowCount > 0
                        color: button.modelData.urgent ? Theme.critical : Theme.occupancy
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activate(button.modelData)
                        onWheel: event => {
                            root.wheelRemainder += event.angleDelta.y / 120;
                            const steps = Math.trunc(root.wheelRemainder);
                            if (steps !== 0) {
                                root.wheelRemainder -= steps;
                                root.scroll(steps);
                            }
                            event.accepted = true;
                        }
                    }

                    Hint {
                        target: button
                        text: (button.special ? "Special · " : "Workspace ") + button.label + "\n" + button.windowCount + (button.windowCount === 1 ? " window" : " windows") + " · " + root.outputName
                        shown: mouse.containsMouse && !mouse.pressed
                    }
                }
            }
        }
    }
}
