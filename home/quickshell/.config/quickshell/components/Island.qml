pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root

    // Dynamic main monitor (follows user priority across boots!)
    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property string requestedMode: isMain ? ShellState.mode : "bar"
    property string activeMode: "bar"
    readonly property bool isBar: activeMode === "bar"
    readonly property bool isModal: isMain && ShellState.modalOpen
    readonly property bool isToast: isMain && activeMode === "toast"

    // Visible if bar is toggled on OR if a notification toast needs to show above fullscreen!
    readonly property bool shouldShowWindow: ShellState.barsVisible || isToast

    // Smooth slide-from-top bar toggle animation
    property bool windowShown: shouldShowWindow
    property bool barSlideIn: shouldShowWindow

    onShouldShowWindowChanged: {
        if (shouldShowWindow) {
            hideWindowTimer.stop();
            windowShown = true;
            barSlideIn = true;
        } else {
            barSlideIn = false;
            hideWindowTimer.restart();
        }
    }

    Timer {
        id: hideWindowTimer
        interval: 260
        onTriggered: {
            if (!root.shouldShowWindow)
                root.windowShown = false;
        }
    }

    // One geometry timeline. Capture the visible rectangle before changing modes;
    // this also makes interrupted/reversed transitions continuous.
    property bool modeMorphing: false
    property string lastModalMode: ""
    property real morphWindowHeight: Settings.barReservedHeight
    property real morphProgress: 1
    property real fromX: 0
    property real fromW: 0
    property real fromH: Settings.barHeight
    property real fromR: Settings.barHeight / 2

    onRequestedModeChanged: transitionTo(requestedMode)

    function transitionTo(nextMode: string): void {
        if (activeMode === nextMode) return;
        geometryAnimation.stop();
        fromX = island.x;
        fromW = island.width;
        fromH = island.height;
        fromR = island.radius;
        if (activeMode !== "bar") lastModalMode = activeMode;
        // Retain the existing full-screen modal surface until collapse completes.
        morphWindowHeight = Math.max(root.height, Settings.barReservedHeight);
        modeMorphing = true;
        morphProgress = 0;
        activeMode = nextMode;
        if (isModal) morphWindowHeight = Math.max(morphWindowHeight, screen?.height ?? 1080);
        else morphWindowHeight = Math.max(morphWindowHeight, Settings.topMargin + expandedHeight + 20);
        geometryAnimation.restart();
    }

    NumberAnimation {
        id: geometryAnimation
        target: root
        property: "morphProgress"
        from: 0
        to: 1
        duration: root.isBar ? 180 : Settings.animationDuration
        easing.type: Easing.OutCubic
        onFinished: {
            root.modeMorphing = false;
            root.lastModalMode = "";
            root.syncBarGeometry();
        }
    }

    // Screen horizontal center: workspaces stay pixel-locked here in bar mode.
    readonly property real screenCenterX: root.width / 2

    // Tight-hugging asymmetric bar geometry (workspaces ALWAYS centered!)
    readonly property real leftContentWidth: leftLoader.item ? leftLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real rightContentWidth: rightLoader.item ? rightLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real wsHalfWidth: workspaces.implicitWidth / 2

    readonly property real barLeft: isMain
        ? Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - Settings.sectionGap - leftContentWidth)
        : Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - Settings.islandPaddingX)

    readonly property real barRight: isMain
        ? Math.min(root.width - Settings.edgeMargin, screenCenterX + wsHalfWidth + Settings.sectionGap + rightContentWidth)
        : Math.min(root.width - Settings.edgeMargin, screenCenterX + wsHalfWidth + Settings.islandPaddingX)

    readonly property real barWidth: Math.max(workspaces.implicitWidth + 2 * Settings.islandPaddingX, barRight - barLeft)

    // Expanded top-centered island geometry
    readonly property real expandedWidth: {
        const cap = Math.max(320, root.width - 2 * Settings.edgeMargin);
        if (activeMode === "launcher") return Math.min(cap, Settings.launcherWidth);
        if (activeMode === "notifications") return Math.min(cap, Settings.notificationHistoryWidth);
        if (activeMode === "power") return Math.min(cap, Settings.powerMenuWidth);
        if (activeMode === "toast") return Math.min(cap, Settings.notificationToastWidth);
        if (activeMode === "capture") return Math.min(cap, Settings.captureWidth);
        if (activeMode === "clipboard") return Math.min(cap, Settings.clipboardWidth);
        if (activeMode === "calculator") return Math.min(cap, Settings.calculatorWidth);
        if (activeMode === "media") return Math.min(cap, Settings.mediaWidth);
        if (activeMode === "calendar") return Math.min(cap, Settings.calendarWidth);
        if (activeMode === "weather") return Math.min(cap, Settings.weatherWidth);
        if (activeMode === "timer") return Math.min(cap, Settings.timerWidth);
        return barWidth;
    }

    readonly property real expandedHeight: {
        if (activeMode === "launcher") return Settings.launcherHeight;
        if (activeMode === "notifications") return historyLoader.item ? historyLoader.item.desiredHeight : 220;
        if (activeMode === "power") return Settings.powerMenuHeight;
        if (activeMode === "toast") return toastLoader.item ? toastLoader.item.implicitHeight : 84;
        if (activeMode === "capture") return Settings.captureHeight;
        if (activeMode === "clipboard") return Settings.clipboardHeight;
        if (activeMode === "calculator") return Settings.calculatorHeight;
        if (activeMode === "media") return Settings.mediaHeight;
        if (activeMode === "calendar") return Settings.calendarHeight;
        if (activeMode === "weather") return Settings.weatherHeight;
        if (activeMode === "timer") return Settings.timerHeight;
        return Settings.barHeight;
    }

    readonly property real targetX: isBar ? barLeft : (root.width - expandedWidth) / 2
    readonly property real targetWidth: isBar ? barWidth : expandedWidth
    readonly property real targetHeight: isBar ? Settings.barHeight : expandedHeight
    readonly property real targetRadius: isBar ? Settings.barHeight / 2 : 20

    // Keep ShellState updated with live main bar geometry (for LockScreen morph + PerfBars responsiveness!)
    function syncBarGeometry(): void {
        if (!isMain)
            return;
        ShellState.mainBarLeft = island.x;
        ShellState.mainBarRight = island.x + island.width;
        ShellState.mainScreenWidth = root.width > 0 ? root.width : (screen?.width ?? 1920);
        if (isBar && !modeMorphing) {
            ShellState.barX = island.x;
            ShellState.barY = Settings.topMargin;
            ShellState.barWidth = island.width;
            ShellState.barHeight = island.height;
            ShellState.barRadius = island.radius;
        }
    }

    Component.onCompleted: Qt.callLater(syncBarGeometry)
    onIsMainChanged: Qt.callLater(syncBarGeometry)
    onWidthChanged: Qt.callLater(syncBarGeometry)

    readonly property bool allowPassThroughFocus: activeMode === "clipboard" && !!clipboardLoader.item?.allowPassThroughFocus

    readonly property var diagnostics: ({
        output: screen?.name,
        main: isMain,
        mode: activeMode,
        islandX: island.x,
        islandWidth: island.width,
        islandHeight: island.height,
        surfaceHeight: root.height,
        morphing: modeMorphing,
        layer: WlrLayershell.layer,
        screenWidth: screen?.width,
        workspaceCenter: workspaces.x + workspaces.width / 2 + island.x,
        workspaces: workspaces.addresses,
        selectedWorkspaceIndex: workspaces.selectedIndex,
        activeSpecial: workspaces.activeSpecial
    })

    visible: windowShown
    anchors.top: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ShellState.barsVisible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: ShellState.barsVisible ? Settings.barReservedHeight : 0

    // Constant height during shrink = zero per-frame Wayland surface reallocation = buttery smooth 144Hz!
    implicitHeight: modeMorphing ? Math.ceil(morphWindowHeight)
        : isModal ? (screen?.height ?? 1080)
        : isBar ? Settings.barReservedHeight
        : Math.ceil(Settings.topMargin + expandedHeight + 20)

    color: Theme.transparent
    WlrLayershell.namespace: "quickshell-island"
    // Overlay layer for toasts & modals so notifications NEVER hide behind fullscreen videos/games!
    WlrLayershell.layer: (isToast || isModal || modeMorphing) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: isModal
        ? (allowPassThroughFocus ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive)
        : WlrKeyboardFocus.None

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

    // Whole-bar aesthetic media pulse shimmer state
    property real sheenProgress: -0.4
    property bool borderPulse: false

    Connections {
        target: ShellState
        function onMediaPulseRevisionChanged(): void {
            if (root.isMain && root.isBar && ShellState.barsVisible) {
                mediaSheenAnim.restart();
            }
        }
    }

    SequentialAnimation {
        id: mediaSheenAnim
        ScriptAction { script: root.borderPulse = true }
        NumberAnimation {
            target: root
            property: "sheenProgress"
            from: -0.35
            to: 1.35
            duration: 720
            easing.type: Easing.InOutCubic
        }
        ScriptAction { script: root.borderPulse = false }
    }

    Rectangle {
        id: island
        x: root.modeMorphing ? root.fromX + (root.targetX - root.fromX) * root.morphProgress : root.targetX
        y: root.barSlideIn ? Settings.topMargin : -(Settings.barHeight + 18)
        width: root.modeMorphing ? root.fromW + (root.targetWidth - root.fromW) * root.morphProgress : root.targetWidth
        height: root.modeMorphing ? root.fromH + (root.targetHeight - root.fromH) * root.morphProgress : root.targetHeight
        radius: root.modeMorphing ? root.fromR + (root.targetRadius - root.fromR) * root.morphProgress : root.targetRadius
        opacity: root.barSlideIn ? 1 : 0
        color: root.isBar ? Theme.panel : Theme.expandedPanel
        border.width: 1
        border.color: root.borderPulse
            ? Theme.accent
            : root.isBar ? Theme.border : Theme.borderStrong
        clip: true

        onXChanged: root.syncBarGeometry()
        onWidthChanged: root.syncBarGeometry()
        onHeightChanged: root.syncBarGeometry()

        Behavior on y {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 200 }
        }
        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }
        Behavior on border.color {
            ColorAnimation { duration: 240 }
        }

        // Aesthetic luminous accent wave sweeping across the whole bar on track/source change!
        Rectangle {
            visible: mediaSheenAnim.running
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            x: (island.width * root.sheenProgress) - width / 2
            width: Math.max(90, island.width * 0.32)
            opacity: 0.42
            z: 5
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.transparent }
                GradientStop { position: 0.5; color: Theme.accent }
                GradientStop { position: 1.0; color: Theme.transparent }
            }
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
            enabled: root.isBar && !root.modeMorphing
            opacity: root.isBar ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: Settings.fastAnimationDuration }
            }

            // Workspaces stay pixel-locked to exact screen horizontal center!
            Workspaces {
                id: workspaces
                x: root.isMain
                    ? (root.screenCenterX - island.x - width / 2)
                    : ((island.width - width) / 2)
                anchors.verticalCenter: parent.verticalCenter
                outputName: root.screen?.name ?? ""
                maxWidth: Math.max(Settings.workspaceActiveMinWidth + 16, Math.min(Settings.workspaceMaxWidth, root.width * (root.isMain ? 0.32 : 0.85)))
            }

            // Left side (Weather, Date/Time, Media) anchored directly left of workspaces
            Loader {
                id: leftLoader
                active: root.isMain
                anchors.right: workspaces.left
                anchors.rightMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: LeftModules {}
            }

            // Right side (Rec, Sound, Mic, Brightness, Profile, Battery, Tray) anchored right of workspaces
            Loader {
                id: rightLoader
                active: root.isMain
                anchors.left: workspaces.right
                anchors.leftMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: RightModules {}
            }
        }

        // === EXPANDED MODES (kept alive during shrink fade for zero frame-0 GC hitch!) ===
        Loader {
            id: launcherLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.launcherWidth)
            height: Settings.launcherHeight
            enabled: root.activeMode === "launcher"
            active: root.activeMode === "launcher" || (root.modeMorphing && root.lastModalMode === "launcher")
            opacity: root.activeMode === "launcher" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: AppLauncher {}
        }

        Loader {
            id: toastLoader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            active: root.activeMode === "toast" && Notifications.activeToast !== null
            sourceComponent: NotificationToast {}
        }

        Loader {
            id: historyLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.notificationHistoryWidth)
            height: item ? item.desiredHeight : 220
            enabled: root.activeMode === "notifications"
            active: root.activeMode === "notifications" || (root.modeMorphing && root.lastModalMode === "notifications")
            opacity: root.activeMode === "notifications" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: NotificationHistory {}
        }

        Loader {
            id: powerLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.powerMenuWidth)
            height: Settings.powerMenuHeight
            enabled: root.activeMode === "power"
            active: root.activeMode === "power" || (root.modeMorphing && root.lastModalMode === "power")
            opacity: root.activeMode === "power" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: PowerMenu {}
        }

        Loader {
            id: captureLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.captureWidth)
            height: Settings.captureHeight
            enabled: root.activeMode === "capture"
            active: root.activeMode === "capture" || (root.modeMorphing && root.lastModalMode === "capture")
            opacity: root.activeMode === "capture" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: CapturePanel {}
        }

        Loader {
            id: clipboardLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.clipboardWidth)
            height: Settings.clipboardHeight
            enabled: root.activeMode === "clipboard"
            active: root.activeMode === "clipboard" || (root.modeMorphing && root.lastModalMode === "clipboard")
            opacity: root.activeMode === "clipboard" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: ClipboardPanel {}
        }

        Loader {
            id: calculatorLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.calculatorWidth)
            height: Settings.calculatorHeight
            enabled: root.activeMode === "calculator"
            active: root.activeMode === "calculator" || (root.modeMorphing && root.lastModalMode === "calculator")
            opacity: root.activeMode === "calculator" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: CalculatorPanel {}
        }

        Loader {
            id: mediaLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.mediaWidth)
            height: Settings.mediaHeight
            enabled: root.activeMode === "media"
            active: root.activeMode === "media" || (root.modeMorphing && root.lastModalMode === "media")
            opacity: root.activeMode === "media" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: MediaPanel {}
        }

        Loader {
            id: calendarLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.calendarWidth)
            height: Settings.calendarHeight
            enabled: root.activeMode === "calendar"
            active: root.activeMode === "calendar" || (root.modeMorphing && root.lastModalMode === "calendar")
            opacity: root.activeMode === "calendar" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: CalendarPanel {}
        }

        Loader {
            id: weatherLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.weatherWidth)
            height: Settings.weatherHeight
            enabled: root.activeMode === "weather"
            active: root.activeMode === "weather" || (root.modeMorphing && root.lastModalMode === "weather")
            opacity: root.activeMode === "weather" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: WeatherPanel {}
        }

        Loader {
            id: timerLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.timerWidth)
            height: Settings.timerHeight
            enabled: root.activeMode === "timer"
            active: root.activeMode === "timer" || (root.modeMorphing && root.lastModalMode === "timer")
            opacity: root.activeMode === "timer" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: TimerScreenTimePanel {}
        }
    }
}
