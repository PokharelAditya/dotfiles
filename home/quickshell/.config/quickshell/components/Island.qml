pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import ".."

PanelWindow {
    id: root

    // Dynamic main monitor (follows user priority across boots!)
    readonly property bool isMain: ShellState.isMainMonitor(screen?.name ?? "")
    readonly property string requestedMode: isMain ? ShellState.mode : "bar"
    property string activeMode: "bar"
    // Both "bar" and "toast" live inside the exact 36px pill height (zero vertical jump!)
    readonly property bool isBar: activeMode === "bar"
    readonly property bool isToast: isMain && activeMode === "toast"
    readonly property bool isPillBar: isBar || isToast
    readonly property bool isModal: isMain && ShellState.modalOpen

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
            osdFocusKind = "";
            focusHoldTimer.stop();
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

    // === UNIFIED WIDTH-ONLY FOCUS PILL SYSTEM (height strictly locked at 36px!) ===
    // Handles: "toast" (notification pill), "volume", "brightness", and "media"
    property string osdFocusKind: ""
    property string displayedFocusKind: ""
    property var cachedToast: null
    property bool focusHovered: false
    property bool focusDragging: false
    property double _lastBrightWheelMs: 0

    readonly property bool isToastActive: isToast && Notifications.activeToast !== null
    readonly property string activeFocusKind: isToastActive ? "toast" : (isBar ? osdFocusKind : "")
    readonly property bool focusActive: activeFocusKind !== ""
    property real focusProgress: focusActive ? 1 : 0
    // When bars are hidden (fullscreen) and a toast slides out, keep it in toast form while sliding off-screen!
    readonly property real effectiveFocusProgress: (!ShellState.barsVisible && displayedFocusKind === "toast") ? 1 : focusProgress

    onActiveFocusKindChanged: {
        if (activeFocusKind !== "") {
            displayedFocusKind = activeFocusKind;
            if (activeFocusKind === "toast") {
                focusHoldTimer.stop();
                osdFocusKind = "";
            }
        }
    }

    onFocusProgressChanged: {
        if (focusProgress < 0.005 && !focusActive)
            displayedFocusKind = "";
    }

    Behavior on focusProgress {
        NumberAnimation {
            duration: root.focusActive ? 225 : 280
            easing.type: root.focusActive ? Easing.OutCubic : Easing.InOutCubic
        }
    }

    function triggerOsdFocus(kind: string, holdMs: int): void {
        if (!root.isMain || !root.isBar || root.modeMorphing || !ShellState.barsVisible || root.isToastActive)
            return;
        root.osdFocusKind = kind;
        root.displayedFocusKind = kind;
        focusHoldTimer.interval = holdMs;
        if (!root.focusHovered && !root.focusDragging)
            focusHoldTimer.restart();
        else
            focusHoldTimer.stop();
    }

    function _updateHoldTimer(): void {
        if (osdFocusKind === "")
            return;
        if (focusHovered || focusDragging) {
            focusHoldTimer.stop();
        } else {
            focusHoldTimer.interval = 650;
            focusHoldTimer.restart();
        }
    }

    onFocusHoveredChanged: _updateHoldTimer()
    onFocusDraggingChanged: _updateHoldTimer()

    Timer {
        id: focusHoldTimer
        interval: 1650
        onTriggered: {
            if (!root.focusHovered && !root.focusDragging)
                root.osdFocusKind = "";
        }
    }

    Connections {
        target: Notifications
        function onActiveToastChanged(): void {
            if (Notifications.activeToast !== null)
                root.cachedToast = Notifications.activeToast;
        }
    }

    Connections {
        target: ShellState
        function onMediaPulseRevisionChanged(): void {
            if (MediaService.hasMedia)
                root.triggerOsdFocus("media", 1800);
        }
        function onVolumeFocusRevisionChanged(): void {
            if (Desktop.audioReady)
                root.triggerOsdFocus("volume", 1550);
        }
        function onBrightnessFocusRevisionChanged(): void {
            if (Desktop.brightnessReady)
                root.triggerOsdFocus("brightness", 1800);
        }
    }

    Connections {
        target: MediaService
        function onHasMediaChanged(): void {
            if (!MediaService.hasMedia && root.osdFocusKind === "media") {
                root.osdFocusKind = "";
                focusHoldTimer.stop();
            }
        }
    }

    // One geometry timeline for bar <-> expanded modal panels.
    // Transitions between "bar" <-> "toast" NEVER touch Wayland surface height (pure 36px width morph!).
    property bool modeMorphing: false
    property bool awaitingExpandSurface: false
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
        const wasPill = (activeMode === "bar" || activeMode === "toast");
        const nextPill = (nextMode === "bar" || nextMode === "toast");

        // Bar <-> Toast stays strictly in 36px pill mode via smooth width-only focusProgress!
        if (wasPill && nextPill && !modeMorphing) {
            if (nextMode === "toast" && Notifications.activeToast !== null)
                cachedToast = Notifications.activeToast;
            activeMode = nextMode;
            return;
        }

        geometryAnimation.stop();
        awaitingExpandSurface = false;
        // Capture current live pill geometry (including if clicking directly from a toast or OSD pill!)
        fromX = island.x;
        fromW = island.width;
        fromH = island.height;
        fromR = island.radius;
        if (!wasPill) lastModalMode = activeMode;
        if (!nextPill) {
            osdFocusKind = "";
            focusHoldTimer.stop();
        }
        morphWindowHeight = Math.max(root.height, Settings.barReservedHeight);
        modeMorphing = true;
        morphProgress = 0;
        activeMode = nextMode;
        if (isModal) morphWindowHeight = Math.max(morphWindowHeight, screen?.height ?? 1080);
        else morphWindowHeight = Math.max(morphWindowHeight, Settings.barReservedHeight);

        if (wasPill && !nextPill && root.height < morphWindowHeight - 4) {
            expandWaitFrames.frames = 0;
            awaitingExpandSurface = true;
        } else {
            geometryAnimation.restart();
        }
    }

    FrameAnimation {
        id: expandWaitFrames
        property int frames: 0
        running: root.awaitingExpandSurface
        onTriggered: {
            frames += 1;
            const ready = root.height >= Math.min(root.morphWindowHeight, root.targetHeight + Settings.topMargin) - 2;
            if ((ready && frames >= 1) || frames >= 4) {
                root.awaitingExpandSurface = false;
                geometryAnimation.restart();
            }
        }
    }

    NumberAnimation {
        id: geometryAnimation
        target: root
        property: "morphProgress"
        from: 0
        to: 1
        duration: root.isPillBar ? 180 : Settings.animationDuration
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

    // Focus pill target width (strictly width-only shrink/resize; height stays locked at 36px!)
    readonly property real rawFocusWidth: {
        const cap = Math.max(240, root.width - 2 * Settings.edgeMargin);
        if (displayedFocusKind === "toast")
            return Math.min(cap, toastPill.desiredWidth);
        if (displayedFocusKind === "volume" || displayedFocusKind === "brightness")
            return Math.min(cap, 272);
        if (displayedFocusKind === "media")
            return Math.min(Math.max(260, root.width * 0.34), Math.max(200, mediaFocusRow.implicitWidth + 28));
        return barWidth;
    }

    property real animatedFocusWidth: rawFocusWidth
    Behavior on animatedFocusWidth {
        enabled: root.effectiveFocusProgress > 0.05
        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    }

    readonly property real focusX: (root.width - animatedFocusWidth) / 2
    readonly property real activeBarX: barLeft + (focusX - barLeft) * effectiveFocusProgress
    readonly property real activeBarWidth: barWidth + (animatedFocusWidth - barWidth) * effectiveFocusProgress

    // Expanded top-centered island geometry
    readonly property real expandedWidth: {
        const cap = Math.max(320, root.width - 2 * Settings.edgeMargin);
        if (activeMode === "launcher") return Math.min(cap, Settings.launcherWidth);
        if (activeMode === "notifications") return Math.min(cap, Settings.notificationHistoryWidth);
        if (activeMode === "power") return Math.min(cap, Settings.powerMenuWidth);
        if (activeMode === "capture") return Math.min(cap, Settings.captureWidth);
        if (activeMode === "clipboard") return Math.min(cap, Settings.clipboardWidth);
        if (activeMode === "calculator") return Math.min(cap, Settings.calculatorWidth);
        if (activeMode === "media") return Math.min(cap, Settings.mediaWidth);
        if (activeMode === "calendar") return Math.min(cap, Settings.calendarWidth);
        if (activeMode === "weather") return Math.min(cap, Settings.weatherWidth);
        if (activeMode === "timer") return Math.min(cap, Settings.timerWidth);
        if (activeMode === "perf") return Math.min(cap, Settings.perfPanelWidth);
        if (activeMode === "controls") return Math.min(cap, Settings.controlCenterWidth);
        return barWidth;
    }

    readonly property real expandedHeight: {
        if (activeMode === "launcher") return Settings.launcherHeight;
        if (activeMode === "notifications") return historyLoader.item ? historyLoader.item.desiredHeight : 220;
        if (activeMode === "power") return Settings.powerMenuHeight;
        if (activeMode === "capture") return Settings.captureHeight;
        if (activeMode === "clipboard") return Settings.clipboardHeight;
        if (activeMode === "calculator") return Settings.calculatorHeight;
        if (activeMode === "media") return mediaLoader.item ? mediaLoader.item.desiredHeight : Settings.mediaHeight;
        if (activeMode === "calendar") return Settings.calendarHeight;
        if (activeMode === "weather") return weatherLoader.item ? weatherLoader.item.desiredHeight : Settings.weatherHeight;
        if (activeMode === "timer") return Settings.timerHeight;
        if (activeMode === "perf") return Settings.perfPanelHeight;
        if (activeMode === "controls") return controlsLoader.item ? controlsLoader.item.desiredHeight : Settings.controlCenterHeight;
        return Settings.barHeight;
    }

    readonly property real targetX: isPillBar ? activeBarX : (root.width - expandedWidth) / 2
    readonly property real targetWidth: isPillBar ? activeBarWidth : expandedWidth
    readonly property real targetHeight: isPillBar ? Settings.barHeight : expandedHeight
    readonly property real targetRadius: isPillBar ? Settings.barHeight / 2 : 20

    // Keep ShellState updated with live main bar geometry (for LockScreen morph + PerfBars responsiveness!)
    function syncBarGeometry(): void {
        if (!isMain)
            return;
        ShellState.mainScreenWidth = root.width > 0 ? root.width : (screen?.width ?? 1920);
        // Keep side perf bars calm during brief pill focus pulses (media, volume, brightness, toast)
        if (effectiveFocusProgress < 0.01) {
            ShellState.mainBarLeft = island.x;
            ShellState.mainBarRight = island.x + island.width;
        }
        if (isBar && !modeMorphing && effectiveFocusProgress < 0.01) {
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

    readonly property color focusAccentColor: {
        if (displayedFocusKind === "toast" && toastPill.isCritical)
            return Theme.critical;
        if (displayedFocusKind === "brightness")
            return Theme.warning;
        return Theme.accent;
    }

    readonly property var diagnostics: ({
        output: screen?.name,
        main: isMain,
        mode: activeMode,
        focusKind: activeFocusKind,
        islandX: island.x,
        islandY: island.y,
        islandWidth: island.width,
        islandHeight: island.height,
        surfaceHeight: root.height,
        exclusiveZone: root.exclusiveZone,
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
    // Exact 46px (topMargin 10 + barHeight 36) so Hyprland gaps_out (10px) yields symmetrical 10px top & bottom gaps!
    exclusiveZone: ShellState.barsVisible ? Settings.barExclusiveHeight : 0

    // Constant height during pill/toast/OSD modes = zero per-frame Wayland surface reallocation!
    implicitHeight: modeMorphing ? Math.ceil(morphWindowHeight)
        : isModal ? (screen?.height ?? 1080)
        : Settings.barReservedHeight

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

    Rectangle {
        id: island
        x: root.modeMorphing ? root.fromX + (root.targetX - root.fromX) * root.morphProgress : root.targetX
        y: root.barSlideIn ? Settings.topMargin : -(Settings.barHeight + 18)
        width: root.modeMorphing ? root.fromW + (root.targetWidth - root.fromW) * root.morphProgress : root.targetWidth
        height: root.modeMorphing ? root.fromH + (root.targetHeight - root.fromH) * root.morphProgress : root.targetHeight
        radius: root.modeMorphing ? root.fromR + (root.targetRadius - root.fromR) * root.morphProgress : root.targetRadius
        opacity: root.barSlideIn ? 1 : 0
        color: root.isPillBar ? Theme.panel : Theme.expandedPanel
        border.width: 1
        border.color: root.effectiveFocusProgress > 0.05 && root.isPillBar
            ? Qt.alpha(root.focusAccentColor, 0.22 + 0.34 * root.effectiveFocusProgress)
            : root.isPillBar ? Theme.border : Theme.borderStrong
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
            ColorAnimation { duration: 180 }
        }

        // Subtle aesthetic inner tint glow during pill focus (classy, never loud!)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.focusAccentColor
            opacity: root.isPillBar ? (root.effectiveFocusProgress * 0.08) : 0
            visible: opacity > 0.002
            z: 0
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
            enabled: root.isBar && !root.modeMorphing && root.effectiveFocusProgress < 0.05
            opacity: root.isPillBar ? Math.max(0, 1 - root.effectiveFocusProgress * 2.4) : 0
            visible: opacity > 0.01

            Behavior on opacity {
                enabled: root.effectiveFocusProgress === 0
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

            // Right side (Rec, Sound, Mic, Profile, Battery, Tray, Settings) anchored right of workspaces
            Loader {
                id: rightLoader
                active: root.isMain
                anchors.left: workspaces.right
                anchors.leftMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: RightModules {}
            }
        }

        // === UNIFIED 36px PILL FOCUS CONTENT (Media / Volume / Brightness / Toast) ===
        Item {
            id: focusPillLayer
            anchors.fill: parent
            enabled: root.isMain && root.isPillBar && !root.modeMorphing && root.effectiveFocusProgress > 0.35
            opacity: root.isPillBar ? Math.max(0, (root.effectiveFocusProgress - 0.30) / 0.70) : 0
            visible: root.isMain && opacity > 0.01

            // Hover detector pauses auto-return timer on any OSD pill!
            onVisibleChanged: {
                if (!visible) {
                    root.focusHovered = false;
                    root.focusDragging = false;
                }
            }

            HoverHandler {
                enabled: root.displayedFocusKind !== "" && root.displayedFocusKind !== "toast"
                onHoveredChanged: root.focusHovered = hovered
            }

            // 1) MEDIA FOCUS PILL
            Item {
                id: mediaFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "media"

                Row {
                    id: mediaFocusRow
                    anchors.centerIn: parent
                    spacing: 9

                    ClippingRectangle {
                        width: 22
                        height: 22
                        radius: 11
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.chipSurface
                        border.width: 1
                        border.color: Theme.borderStrong

                        Image {
                            id: focusArt
                            anchors.fill: parent
                            source: (focusPillLayer.visible && mediaFocusView.visible) ? MediaService.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: focusArt.status !== Image.Ready
                            text: "󰎈"
                            color: Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: 12
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            text: MediaService.trackTitle || MediaService.playerIdentity
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, 170)
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            visible: MediaService.trackArtist !== ""
                            text: "· " + MediaService.trackArtist
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, 120)
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        height: 14

                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                readonly property int level: MediaService.visualizerEnabled ? (MediaService.cavaBars[index * 2] ?? 25) : 40
                                width: 3
                                height: MediaService.isPlaying ? Math.max(4, Math.round(4 + (level / 100.0) * 10)) : 4
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.accent
                                Behavior on height { NumberAnimation { duration: 60 } }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    property double lastWheelMs: 0
                    onClicked: event => {
                        if (event.button === Qt.RightButton || event.button === Qt.MiddleButton)
                            MediaService.togglePlaying();
                        else
                            ShellState.openMedia();
                    }
                    onWheel: event => {
                        const now = Date.now();
                        if (now - lastWheelMs < 180) {
                            event.accepted = true;
                            return;
                        }
                        lastWheelMs = now;
                        if (event.angleDelta.y > 0)
                            MediaService.previous();
                        else if (event.angleDelta.y < 0)
                            MediaService.next();
                        event.accepted = true;
                    }
                }
            }

            // 2) VOLUME FOCUS PILL (scroll anywhere, drag/click slider, left-click icon = mixer, right-click = mute)
            Item {
                id: volumeFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "volume"

                // Background scroll & right-click mute catcher across the entire pill
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton | Qt.MiddleButton
                    property real wheelRem: 0
                    onClicked: Desktop.toggleMute(false)
                    onWheel: event => {
                        wheelRem += event.angleDelta.y / 120;
                        const steps = Math.trunc(wheelRem);
                        if (steps !== 0) {
                            wheelRem -= steps;
                            Desktop.adjustVolume(steps);
                        }
                        event.accepted = true;
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    spacing: 9

                    // Audio device icon button (Left-click opens mixer, Right-click toggles mute!)
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: volIconMouse.containsMouse ? Theme.hover : Theme.transparent

                        Text {
                            anchors.centerIn: parent
                            text: Desktop.audioIcon
                            color: (Desktop.muted || Desktop.volume === 0) ? Theme.subtle : Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: Settings.iconSize + 1
                        }

                        MouseArea {
                            id: volIconMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            property real wheelRem: 0
                            onClicked: event => {
                                if (event.button === Qt.LeftButton)
                                    Quickshell.execDetached(Settings.audioMixerCommand);
                                else
                                    Desktop.toggleMute(false);
                            }
                            onWheel: event => {
                                wheelRem += event.angleDelta.y / 120;
                                const steps = Math.trunc(wheelRem);
                                if (steps !== 0) {
                                    wheelRem -= steps;
                                    Desktop.adjustVolume(steps);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    // Draggable & clickable Volume slider track
                    Item {
                        id: focusVolTrack
                        width: Math.max(80, parent.width - 84)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property real ratio: Desktop.muted ? 0 : Math.max(0, Math.min(1, Desktop.volume / 100.0))

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: focusVolSliderMouse.containsMouse || focusVolSliderMouse.pressed ? 7 : 6
                            radius: height / 2
                            color: Theme.sliderTrack

                            Rectangle {
                                width: parent.width * focusVolTrack.ratio
                                height: parent.height
                                radius: parent.radius
                                color: Desktop.muted ? Theme.subtle : Theme.accent

                                Behavior on width {
                                    enabled: !focusVolSliderMouse.pressed
                                    NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        MouseArea {
                            id: focusVolSliderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            property real wheelRem: 0

                            function apply(xPos: real): void {
                                Desktop.setVolumePercent(Math.max(0, Math.min(100, (xPos / Math.max(1, focusVolTrack.width)) * 100)));
                            }

                            onPressed: event => {
                                if (event.button === Qt.RightButton || event.button === Qt.MiddleButton) {
                                    Desktop.toggleMute(false);
                                    return;
                                }
                                root.focusDragging = true;
                                apply(event.x);
                            }
                            onPositionChanged: event => {
                                if (pressed && (event.buttons & Qt.LeftButton))
                                    apply(event.x);
                            }
                            onReleased: root.focusDragging = false
                            onCanceled: root.focusDragging = false
                            onWheel: event => {
                                wheelRem += event.angleDelta.y / 120;
                                const steps = Math.trunc(wheelRem);
                                if (steps !== 0) {
                                    wheelRem -= steps;
                                    Desktop.adjustVolume(steps);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    // Volume % / Muted readout
                    Text {
                        width: 40
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: Desktop.muted ? "Mute" : (Desktop.volume + "%")
                        textFormat: Text.PlainText
                        color: Desktop.muted ? Theme.subtle : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: Font.DemiBold
                    }
                }
            }

            // 3) BRIGHTNESS FOCUS PILL (scrollable anywhere on hover & draggable slider!)
            Item {
                id: brightnessFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "brightness"

                function handleBrightWheel(angleY: int): void {
                    const now = Date.now();
                    if (now - root._lastBrightWheelMs < 45)
                        return;
                    root._lastBrightWheelMs = now;
                    if (angleY > 0)
                        Desktop.adjustBrightness(1);
                    else if (angleY < 0)
                        Desktop.adjustBrightness(-1);
                }

                // Scroll catcher across the whole brightness pill
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: event => {
                        brightnessFocusView.handleBrightWheel(event.angleDelta.y);
                        event.accepted = true;
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        width: 22
                        horizontalAlignment: Text.AlignHCenter
                        anchors.verticalCenter: parent.verticalCenter
                        text: Desktop.brightnessIcon
                        color: Theme.warning
                        font.family: Theme.iconFont
                        font.pixelSize: Settings.iconSize + 1
                    }

                    Item {
                        id: focusBrightTrack
                        width: Math.max(80, parent.width - 84)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property real ratio: Math.max(0, Math.min(1, Desktop.brightness / 100.0))

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: focusBrightSliderMouse.containsMouse || focusBrightSliderMouse.pressed ? 7 : 6
                            radius: height / 2
                            color: Theme.sliderTrack

                            Rectangle {
                                width: parent.width * focusBrightTrack.ratio
                                height: parent.height
                                radius: parent.radius
                                color: Theme.warning

                                Behavior on width {
                                    enabled: !focusBrightSliderMouse.pressed
                                    NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        MouseArea {
                            id: focusBrightSliderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            function apply(xPos: real): void {
                                Desktop.setBrightnessPercent(Math.max(1, Math.min(100, Math.round((xPos / Math.max(1, focusBrightTrack.width)) * 100))));
                            }

                            onPressed: event => {
                                root.focusDragging = true;
                                apply(event.x);
                            }
                            onPositionChanged: event => {
                                if (pressed)
                                    apply(event.x);
                            }
                            onReleased: root.focusDragging = false
                            onCanceled: root.focusDragging = false
                            onWheel: event => {
                                brightnessFocusView.handleBrightWheel(event.angleDelta.y);
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        width: 40
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: Desktop.brightness + "%"
                        textFormat: Text.PlainText
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: Font.DemiBold
                    }
                }
            }

            // 4) NOTIFICATION TOAST PILL (strictly 36px height, zero vertical jump!)
            NotificationToast {
                id: toastPill
                anchors.fill: parent
                visible: root.displayedFocusKind === "toast"
                item: Notifications.activeToast || root.cachedToast
            }
        }

        // === EXPANDED MODAL PANELS (kept alive during shrink fade for zero frame-0 GC hitch!) ===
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
            height: item ? item.desiredHeight : Settings.mediaHeight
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
            height: item ? item.desiredHeight : Settings.weatherHeight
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

        Loader {
            id: perfLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.perfPanelWidth)
            height: Settings.perfPanelHeight
            enabled: root.activeMode === "perf"
            active: root.activeMode === "perf" || (root.modeMorphing && root.lastModalMode === "perf")
            opacity: root.activeMode === "perf" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: PerformancePanel {}
        }

        Loader {
            id: controlsLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 24, Settings.controlCenterWidth)
            height: item ? item.desiredHeight : Settings.controlCenterHeight
            enabled: root.activeMode === "controls"
            active: root.activeMode === "controls" || (root.modeMorphing && root.lastModalMode === "controls")
            opacity: root.activeMode === "controls" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 110 } }
            sourceComponent: ControlCenterPanel {}
        }
    }
}
