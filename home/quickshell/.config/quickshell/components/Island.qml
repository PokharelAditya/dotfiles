pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root

    readonly property bool laptop: Settings.isLaptop(screen?.name ?? "")
    readonly property string activeMode: laptop ? ShellState.mode : "bar"
    readonly property bool isBar: activeMode === "bar"
    readonly property bool isModal: laptop && ShellState.modalOpen

    // Screen horizontal center: workspaces stay pixel-locked here in bar mode.
    readonly property real screenCenterX: root.width / 2

    // Tight-hugging asymmetric bar geometry (workspaces ALWAYS centered!)
    readonly property real leftContentWidth: leftLoader.item ? leftLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real rightContentWidth: rightLoader.item ? rightLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real wsHalfWidth: workspaces.implicitWidth / 2

    readonly property real barLeft: laptop
        ? Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - Settings.sectionGap - leftContentWidth)
        : Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - Settings.islandPaddingX)

    readonly property real barRight: laptop
        ? Math.min(root.width - Settings.edgeMargin, screenCenterX + wsHalfWidth + Settings.sectionGap + rightContentWidth)
        : Math.min(root.width - Settings.edgeMargin, screenCenterX + wsHalfWidth + Settings.islandPaddingX)

    readonly property real barWidth: Math.max(workspaces.implicitWidth + 2 * Settings.islandPaddingX, barRight - barLeft)

    // Expanded top-centered island geometry for Launcher / Notifications / Power / Toast
    readonly property real expandedWidth: {
        const cap = Math.max(320, root.width - 2 * Settings.edgeMargin);
        if (activeMode === "launcher")
            return Math.min(cap, Settings.launcherWidth);
        if (activeMode === "notifications")
            return Math.min(cap, Settings.notificationHistoryWidth);
        if (activeMode === "power")
            return Math.min(cap, Settings.powerMenuWidth);
        if (activeMode === "toast")
            return Math.min(cap, Settings.notificationToastWidth);
        return barWidth;
    }

    readonly property real expandedHeight: {
        if (activeMode === "launcher")
            return Settings.launcherHeight;
        if (activeMode === "notifications")
            return historyLoader.item ? historyLoader.item.desiredHeight : 220;
        if (activeMode === "power")
            return Settings.powerMenuHeight;
        if (activeMode === "toast")
            return toastLoader.item ? toastLoader.item.implicitHeight : 84;
        return Settings.barHeight;
    }

    readonly property real targetX: isBar ? barLeft : (root.width - expandedWidth) / 2
    readonly property real targetWidth: isBar ? barWidth : expandedWidth
    readonly property real targetHeight: isBar ? Settings.barHeight : expandedHeight
    readonly property real targetRadius: isBar ? Settings.barHeight / 2 : 20

    readonly property var diagnostics: ({
        output: screen?.name,
        laptop: laptop,
        mode: activeMode,
        islandX: island.x,
        islandWidth: island.width,
        islandHeight: island.height,
        screenWidth: screen?.width,
        workspaceCenter: workspaces.x + workspaces.width / 2 + island.x,
        workspaces: workspaces.addresses,
        selectedWorkspaceIndex: workspaces.selectedIndex,
        activeSpecial: workspaces.activeSpecial
    })

    // 3 anchors (top/left/right) keeps exclusiveZone rock-solid even when expanding!
    anchors.top: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Settings.barReservedHeight
    implicitHeight: isModal
        ? (screen?.height ?? 1080)
        : (isBar && island.height <= Settings.barHeight + 1)
            ? Settings.barReservedHeight
            : Math.ceil(Settings.topMargin + Math.max(targetHeight, island.height) + 18)

    color: Theme.transparent
    WlrLayershell.namespace: "quickshell-island"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: isModal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // In bar/toast modes, only the rounded island receives pointer events.
    // In modal modes, the transparent area catches outside clicks to dismiss cleanly.
    Region {
        id: islandMask
        item: island
        radius: Math.round(island.radius)
    }
    mask: isModal ? null : islandMask

    // Transparent full-screen click-outside catcher active only in modal modes
    MouseArea {
        anchors.fill: parent
        visible: root.isModal
        onPressed: ShellState.closeOverlay()
    }

    Rectangle {
        id: island
        x: root.targetX
        y: Settings.topMargin
        width: root.targetWidth
        height: root.targetHeight
        radius: root.targetRadius
        color: root.isBar ? Theme.panel : Theme.expandedPanel
        border.width: 1
        border.color: root.isBar ? Theme.border : Theme.borderStrong
        clip: true

        Behavior on x {
            NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
        }
        Behavior on width {
            NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
        }
        Behavior on radius {
            NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        // Prevent clicks inside the island from propagating to the outside catcher
        MouseArea {
            anchors.fill: parent
            visible: root.isModal
            z: -1
        }

        // === BAR MODE CONTENT ===
        Item {
            id: barLayer
            anchors.fill: parent
            opacity: root.isBar ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: Settings.fastAnimationDuration }
            }

            // Workspaces stay pixel-locked to exact screen horizontal center!
            Workspaces {
                id: workspaces
                x: root.laptop
                    ? (root.screenCenterX - island.x - width / 2)
                    : ((island.width - width) / 2)
                anchors.verticalCenter: parent.verticalCenter
                outputName: root.screen?.name ?? ""
                maxWidth: Math.max(Settings.workspaceActiveMinWidth + 16, Math.min(Settings.workspaceMaxWidth, root.width * (root.laptop ? 0.36 : 0.85)))
            }

            // Left side (Clock, Battery) anchored directly left of workspaces
            Loader {
                id: leftLoader
                active: root.laptop
                anchors.right: workspaces.left
                anchors.rightMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: LeftModules {}
            }

            // Right side (Sound, Mic, Brightness, Tray drawer) anchored directly right of workspaces
            Loader {
                id: rightLoader
                active: root.laptop
                anchors.left: workspaces.right
                anchors.leftMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: RightModules {}
            }
        }

        // === APP LAUNCHER MODE ===
        Loader {
            id: launcherLoader
            anchors.fill: parent
            active: root.activeMode === "launcher"
            sourceComponent: AppLauncher {}
        }

        // === NOTIFICATION TOAST MODE ===
        Loader {
            id: toastLoader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            active: root.activeMode === "toast" && Notifications.activeToast !== null
            sourceComponent: NotificationToast {}
        }

        // === NOTIFICATION HISTORY MODE ===
        Loader {
            id: historyLoader
            anchors.fill: parent
            active: root.activeMode === "notifications"
            sourceComponent: NotificationHistory {}
        }

        // === POWER MENU MODE ===
        Loader {
            id: powerLoader
            anchors.fill: parent
            active: root.activeMode === "power"
            sourceComponent: PowerMenu {}
        }
    }
}
