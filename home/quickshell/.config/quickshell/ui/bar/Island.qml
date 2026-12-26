pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "../.."
import "../panels"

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

    // Wait for persisted StateStore.loaded before revealing any bar so startup/reload
    // smoothly glides in directly on the saved display without flashing on the laptop display!
    readonly property bool shouldShowWindow: StateStore.loaded && (ShellState.barsVisible || isToast)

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
    // Handles: "toast" (notification pill), "volume", "brightness", "kbd" (keyboard backlight), and "media"
    property string osdFocusKind: ""
    property string displayedFocusKind: ""
    property var cachedToast: null
    property bool focusHovered: false
    property bool focusDragging: false
    property var volWheelState: ({ acc: 0 })
    property var brightWheelState: ({ acc: 0 })
    property var kbdWheelState: ({ acc: 0 })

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
            duration: root.focusActive ? 280 : 320
            easing.type: root.focusActive ? Easing.OutQuart : Easing.InOutCubic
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
        function onToggleTrayRequested(): void {
            if (!root.isMain || !rightLoader.item)
                return;
            focusHoldTimer.stop();
            root.osdFocusKind = "";
            rightLoader.item.toggleTray();
        }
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
        function onKbdFocusRevisionChanged(): void {
            if (ProfileService.kbdAvailable)
                root.triggerOsdFocus("kbd", 1800);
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
        duration: root.isPillBar ? Settings.panelCloseDuration : Settings.panelOpenDuration
        easing.type: root.isPillBar ? Easing.InOutCubic : Easing.OutQuart
        onFinished: {
            root.modeMorphing = false;
            root.lastModalMode = "";
            root.syncBarGeometry();
        }
    }

    // Effective screen width (always use screen.width while unmapped so default ~100px unmapped width never corrupts geometry!)
    readonly property real effectiveScreenWidth: (root.visible && root.width >= 300) ? root.width : (screen?.width ?? 1920)
    // Screen horizontal center: workspaces stay pixel-locked here in bar mode.
    readonly property real screenCenterX: effectiveScreenWidth / 2

    // Tight-hugging asymmetric bar geometry on main display; ultra-clean minimal capsule on secondary displays!
    readonly property real secondaryPadX: 4
    readonly property real secondaryBarHeight: Settings.workspaceHeight + 6
    readonly property real pillHeight: isMain ? Settings.barHeight : secondaryBarHeight

    readonly property real leftContentWidth: leftLoader.item ? leftLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real rightContentWidth: rightLoader.item ? rightLoader.item.implicitWidth + Settings.islandPaddingX : Settings.islandPaddingX
    readonly property real wsHalfWidth: workspaces.implicitWidth / 2

    readonly property real barLeft: isMain
        ? Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - Settings.sectionGap - leftContentWidth)
        : Math.max(Settings.edgeMargin, screenCenterX - wsHalfWidth - secondaryPadX)

    readonly property real barRight: isMain
        ? Math.min(effectiveScreenWidth - Settings.edgeMargin, screenCenterX + wsHalfWidth + Settings.sectionGap + rightContentWidth)
        : Math.min(effectiveScreenWidth - Settings.edgeMargin, screenCenterX + wsHalfWidth + secondaryPadX)

    readonly property real barWidth: isMain
        ? Math.max(workspaces.implicitWidth + 2 * Settings.islandPaddingX, barRight - barLeft)
        : Math.max(workspaces.implicitWidth + 2 * secondaryPadX, barRight - barLeft)

    // Global maximum width rule: EVERY expanded panel / media / notification / focus pill
    // NEVER exceeds the bar's current width (minimum unaffected so compact pills stay compact!).
    readonly property real barMaxWidth: Math.min(effectiveScreenWidth - 2 * Settings.edgeMargin, barWidth)

    // Focus pill target width (strictly width-only shrink/resize; height stays locked at 36px!)
    readonly property real rawFocusWidth: {
        const cap = barMaxWidth;
        if (displayedFocusKind === "toast")
            return Math.min(cap, toastPill.desiredWidth);
        if (displayedFocusKind === "volume" || displayedFocusKind === "brightness" || displayedFocusKind === "kbd")
            return Math.min(cap, 272);
        if (displayedFocusKind === "media")
            return Math.min(cap, mediaFocusView.desiredWidth);
        return barWidth;
    }

    property real animatedFocusWidth: rawFocusWidth
    Behavior on animatedFocusWidth {
        enabled: root.effectiveFocusProgress > 0.05
        NumberAnimation { duration: 250; easing.type: Easing.OutQuart }
    }

    readonly property real focusX: (effectiveScreenWidth - animatedFocusWidth) / 2
    readonly property real activeBarX: barLeft + (focusX - barLeft) * effectiveFocusProgress
    readonly property real activeBarWidth: barWidth + (animatedFocusWidth - barWidth) * effectiveFocusProgress

    // Expanded top-centered island geometry (capped strictly at barMaxWidth = bar's current width!)
    readonly property real expandedWidth: {
        const cap = barMaxWidth;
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
        if (activeMode === "timer") return timerLoader.item ? timerLoader.item.desiredHeight : Settings.timerHeight;
        if (activeMode === "perf") return Settings.perfPanelHeight;
        if (activeMode === "controls") return controlsLoader.item ? controlsLoader.item.desiredHeight : Settings.controlCenterHeight;
        return pillHeight;
    }

    readonly property real targetX: isPillBar ? activeBarX : (effectiveScreenWidth - expandedWidth) / 2
    readonly property real targetWidth: isPillBar ? activeBarWidth : expandedWidth
    readonly property real targetHeight: isPillBar ? pillHeight : expandedHeight
    readonly property real targetRadius: isPillBar ? pillHeight / 2 : 20

    // Keep ShellState updated with TRUE resting bar geometry (never polluted by focus pills or modal morphs!)
    // This completely prevents PerfBarLeft CPU%/GPU% flicker and PerfBarRight disappearance on all monitors!
    function syncBarGeometry(): void {
        if (!isMain)
            return;
        ShellState.mainScreenWidth = effectiveScreenWidth;
        // Update resting bar geometry only while the bar itself is in resting bar mode.
        // Focus pills (media/volume/brightness/kbd/toast) and expanded panels never alter the
        // resting bar width, so perf bars stay flicker-free and panel max-width stays accurate!
        if (activeMode === "bar" && !modeMorphing && effectiveFocusProgress < 0.01) {
            ShellState.mainBarLeft = barLeft;
            ShellState.mainBarRight = barRight;
            ShellState.barX = barLeft;
            ShellState.barY = Settings.topMargin;
            ShellState.barWidth = barWidth;
            ShellState.barHeight = Settings.barHeight;
            ShellState.barRadius = Settings.barHeight / 2;
        }
    }

    Component.onCompleted: Qt.callLater(syncBarGeometry)
    onIsMainChanged: syncBarGeometry()
    onBarLeftChanged: syncBarGeometry()
    onBarRightChanged: syncBarGeometry()
    onEffectiveScreenWidthChanged: syncBarGeometry()
    onEffectiveFocusProgressChanged: {
        if (effectiveFocusProgress < 0.01)
            Qt.callLater(syncBarGeometry);
    }

    readonly property bool allowPassThroughFocus: activeMode === "clipboard" && !!clipboardLoader.item?.allowPassThroughFocus

    readonly property color focusAccentColor: {
        if (displayedFocusKind === "toast" && toastPill.isCritical)
            return Theme.critical;
        if (displayedFocusKind === "brightness")
            return Theme.warning;
        if (displayedFocusKind === "kbd")
            return Theme.tertiary;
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
        barWidth: barWidth,
        barMaxWidth: barMaxWidth,
        leftWidth: leftContentWidth,
        rightWidth: rightContentWidth,
        trayOpen: rightLoader.item?.trayOpen ?? false,
        wsWidth: workspaces.implicitWidth,
        surfaceHeight: root.height,
        exclusiveZone: root.exclusiveZone,
        morphing: modeMorphing,
        layer: WlrLayershell.layer,
        keyboardFocus: WlrLayershell.keyboardFocus,
        allowPassThroughFocus: root.allowPassThroughFocus,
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
    exclusionMode: (StateStore.loaded && ShellState.barsVisible) ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (StateStore.loaded && ShellState.barsVisible) ? (Settings.topMargin + pillHeight) : 0

    // Constant height during pill/toast/OSD modes = zero per-frame Wayland surface reallocation!
    implicitHeight: modeMorphing ? Math.ceil(morphWindowHeight)
        : isModal ? (screen?.height ?? 1080)
        : Settings.barReservedHeight

    color: Theme.transparent
    WlrLayershell.namespace: "quickshell-island"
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
    // The modal click catcher spans the display; the glass never should.
    BackgroundEffect.blurRegion: islandMask

    // Transparent full-screen click-outside catcher active only in modal modes
    MouseArea {
        anchors.fill: parent
        visible: root.isModal
        onPressed: ShellState.closeOverlay()
    }

    ClippingRectangle {
        id: island
        x: root.modeMorphing ? root.fromX + (root.targetX - root.fromX) * root.morphProgress : root.targetX
        y: root.barSlideIn ? Settings.topMargin : -(root.pillHeight + 18)
        width: root.modeMorphing ? root.fromW + (root.targetWidth - root.fromW) * root.morphProgress : root.targetWidth
        height: root.modeMorphing ? root.fromH + (root.targetHeight - root.fromH) * root.morphProgress : root.targetHeight
        radius: root.modeMorphing ? root.fromR + (root.targetRadius - root.fromR) * root.morphProgress : root.targetRadius
        opacity: root.barSlideIn ? 1 : 0
        color: root.isPillBar ? Theme.panel : Theme.expandedPanel
        // Border removed on secondary workspace-only monitors for an ultra-clean minimal look!
        border.width: root.isMain ? 1 : 0
        border.color: root.effectiveFocusProgress > 0.05 && root.isPillBar
            ? Qt.alpha(root.focusAccentColor, 0.22 + 0.34 * root.effectiveFocusProgress)
            : root.isPillBar ? Theme.border : Theme.borderStrong
        contentUnderBorder: false

        Behavior on y {
            NumberAnimation { duration: 320; easing.type: Easing.OutQuart }
        }
        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }
        Behavior on border.color {
            ColorAnimation { duration: 220 }
        }

        // A soft frosted-glass reflection at the upper edge, without an extra blur pass.
        Rectangle {
            anchors.fill: parent
            radius: island.radius
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.foreground, 0.065) }
                GradientStop { position: 0.45; color: Qt.alpha(Theme.foreground, 0.015) }
                GradientStop { position: 0.78; color: Qt.alpha(Theme.foreground, 0) }
            }
        }

        // Crisp 1px top specular glass rim (fades softly toward corners)
        Rectangle {
            visible: root.isMain
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, island.width - island.radius * 2)
            height: 1
            z: 20
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.transparent }
                GradientStop { position: 0.25; color: Qt.alpha(Theme.foreground, 0.14) }
                GradientStop { position: 0.5; color: Qt.alpha(Theme.foreground, 0.22) }
                GradientStop { position: 0.75; color: Qt.alpha(Theme.foreground, 0.14) }
                GradientStop { position: 1.0; color: Theme.transparent }
            }
        }

        // Subtle aesthetic inner tint glow during pill focus
        Rectangle {
            anchors.fill: parent
            radius: island.radius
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
            // Keep laid out (never visible:false) so resting bar geometry/implicitWidth stays
            // completely stable during focus pills, toasts, and modal panels!
            visible: true

            Behavior on opacity {
                enabled: root.effectiveFocusProgress === 0
                NumberAnimation { duration: Settings.fastAnimationDuration }
            }

            // Workspaces stay pixel-locked to exact screen horizontal center!
            Workspaces {
                id: workspaces
                compact: !root.isMain
                x: root.isMain
                    ? (root.screenCenterX - island.x - width / 2)
                    : ((island.width - width) / 2)
                anchors.verticalCenter: parent.verticalCenter
                outputName: root.screen?.name ?? ""
                maxWidth: Math.max(Settings.workspaceActiveMinWidth + 16, Math.min(Settings.workspaceMaxWidth, root.effectiveScreenWidth * (root.isMain ? 0.32 : 0.85)))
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

            // Right side (Rec, Sound, Mic, Profile, Battery, Notifications, Tray) anchored right of workspaces
            Loader {
                id: rightLoader
                active: root.isMain
                anchors.left: workspaces.right
                anchors.leftMargin: Settings.sectionGap
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: RightModules {}
            }
        }

        // === UNIFIED 36px PILL FOCUS CONTENT (Media / Volume / Brightness / Kbd Backlight / Toast) ===
        Item {
            id: focusPillLayer
            anchors.fill: parent
            enabled: root.isMain && root.isPillBar && !root.modeMorphing && root.effectiveFocusProgress > 0.35
            opacity: root.isPillBar ? Math.max(0, (root.effectiveFocusProgress - 0.30) / 0.70) : 0
            visible: root.isMain && opacity > 0.01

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

            // 1) MEDIA FOCUS PILL (strictly constrained inside margins — zero edge overflow on long titles!)
            Item {
                id: mediaFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "media"
                readonly property real padding: 11
                readonly property real artistWidth: Math.min(mfArtist.implicitWidth, 130)
                readonly property real fixedWidth: cover.width + equalizer.width + 2 * mediaFocusRow.spacing
                readonly property real desiredWidth: Math.ceil(2 * padding + fixedWidth + mfTitle.implicitWidth
                    + (artistWidth > 0 ? metadata.spacing + artistWidth : 0))

                Row {
                    id: mediaFocusRow
                    anchors.centerIn: parent
                    width: Math.max(0, Math.min(parent.width, mediaFocusView.desiredWidth) - 2 * mediaFocusView.padding)
                    height: parent.height
                    spacing: 10

                    ClippingRectangle {
                        id: cover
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
                            sourceSize: Qt.size(48, 48)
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

                    // Reserve the artist's actual width first, so short artists
                    // leave space for the title rather than a gap before Cava.
                    Item {
                        width: Math.max(0, mediaFocusRow.width - mediaFocusView.fixedWidth)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true

                        Row {
                            id: metadata
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            spacing: 6
                            readonly property real artistSpace: mediaFocusView.artistWidth > 0
                                ? Math.min(mediaFocusView.artistWidth, Math.max(width * 0.38, width - mfTitle.implicitWidth - spacing)) : 0

                            Text {
                                id: mfTitle
                                text: MediaService.trackTitle.trim() || MediaService.playerIdentity
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                width: Math.max(0, parent.width - (metadata.artistSpace > 0 ? metadata.artistSpace + metadata.spacing : 0))
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                id: mfArtist
                                visible: metadata.artistSpace > 0
                                width: metadata.artistSpace
                                text: MediaService.trackArtist.trim() ? "· " + MediaService.trackArtist.trim() : ""
                                horizontalAlignment: Text.AlignRight
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize + 1
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Row {
                        id: equalizer
                        width: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        height: 14

                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                readonly property int level: mediaFocusView.visible && MediaService.visualizerEnabled ? (MediaService.cavaBars[index * 2] ?? 25) : 40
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
                    id: mediaFocusMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    property double lastTrackWheelMs: 0
                    property real tpTrackAcc: 0
                    property var volAcc: ({ acc: 0 })
                    onClicked: event => {
                        const gesture = event.button === Qt.RightButton ? "right" : event.button === Qt.MiddleButton ? "middle" : "left";
                        MediaService.runBarAction(Keybinds.barAction("media", gesture));
                    }
                    onWheel: event => {
                        MediaService.handleBarWheel(event, mediaFocusMouse);
                        event.accepted = true;
                    }
                }
            }

            // 2) VOLUME FOCUS PILL (mouse +/-5%, touchpad +/-1% horiz/vert; ratio-animated so zero drop-from-100!)
            Item {
                id: volumeFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "volume"

                function handleVolWheel(event: var): void {
                    const v = Keybinds.scroll.volume;
                    const d = Desktop.consumeLevelWheel(event, root.volWheelState, v.mouseStep, v.touchpadStep, v.touchpadThreshold);
                    if (d !== 0)
                        Desktop.adjustVolumeBy(d);
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton | Qt.MiddleButton
                    onClicked: Desktop.toggleMute(false)
                    onWheel: event => {
                        volumeFocusView.handleVolWheel(event);
                        event.accepted = true;
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    spacing: 9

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
                            onClicked: event => {
                                if (event.button === Qt.LeftButton)
                                    Quickshell.execDetached(Settings.audioMixerCommand);
                                else
                                    Desktop.toggleMute(false);
                            }
                            onWheel: event => {
                                volumeFocusView.handleVolWheel(event);
                                event.accepted = true;
                            }
                        }
                    }

                    Item {
                        id: focusVolTrack
                        width: Math.max(80, parent.width - 84)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property real ratio: Desktop.muted ? 0 : Math.max(0, Math.min(1, Desktop.volume / 100.0))
                        property real displayRatio: ratio
                        Behavior on displayRatio {
                            enabled: !focusVolSliderMouse.pressed
                            NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: focusVolSliderMouse.containsMouse || focusVolSliderMouse.pressed ? 7 : 6
                            radius: height / 2
                            color: Theme.sliderTrack
                            clip: true

                            Rectangle {
                                width: parent.width * focusVolTrack.displayRatio
                                height: parent.height
                                radius: parent.radius
                                color: Desktop.muted ? Theme.subtle : Theme.accent
                            }
                        }

                        MouseArea {
                            id: focusVolSliderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor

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
                                volumeFocusView.handleVolWheel(event);
                                event.accepted = true;
                            }
                        }
                    }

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

            // 3) BRIGHTNESS FOCUS PILL (mouse +/-10%, touchpad +/-1% horiz/vert; ratio-animated so zero drop-from-100!)
            Item {
                id: brightnessFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "brightness"

                function handleBrightWheel(event: var): void {
                    const b = Keybinds.scroll.brightness;
                    const d = Desktop.consumeLevelWheel(event, root.brightWheelState, b.mouseStep, b.touchpadStep, b.touchpadThreshold);
                    if (d !== 0)
                        Desktop.adjustBrightnessBy(d);
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: event => {
                        brightnessFocusView.handleBrightWheel(event);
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
                        property real displayRatio: ratio
                        Behavior on displayRatio {
                            enabled: !focusBrightSliderMouse.pressed
                            NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: focusBrightSliderMouse.containsMouse || focusBrightSliderMouse.pressed ? 7 : 6
                            radius: height / 2
                            color: Theme.sliderTrack
                            clip: true

                            Rectangle {
                                width: parent.width * focusBrightTrack.displayRatio
                                height: parent.height
                                radius: parent.radius
                                color: Theme.warning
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
                                brightnessFocusView.handleBrightWheel(event);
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

            // 4) KEYBOARD BACKLIGHT FOCUS PILL (via asusd Aura D-Bus; Off / Low / Med / High!)
            Item {
                id: kbdFocusView
                anchors.fill: parent
                visible: root.displayedFocusKind === "kbd"

                function handleKbdWheel(event: var): void {
                    const k = Keybinds.scroll.keyboardBacklight;
                    const d = Desktop.consumeLevelWheel(event, root.kbdWheelState, k.mouseStep, k.touchpadStep, k.touchpadThreshold);
                    if (d !== 0)
                        ProfileService.adjustKbdBacklight(d > 0 ? 1 : -1);
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: event => {
                        kbdFocusView.handleKbdWheel(event);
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
                        text: ProfileService.kbdIcon
                        color: ProfileService.kbdLevel > 0 ? Theme.tertiary : Theme.subtle
                        font.family: Theme.iconFont
                        font.pixelSize: Settings.iconSize + 1
                    }

                    Item {
                        id: focusKbdTrack
                        width: Math.max(80, parent.width - 84)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property real ratio: ProfileService.kbdMax > 0
                            ? Math.max(0, Math.min(1, ProfileService.kbdLevel / ProfileService.kbdMax))
                            : 0
                        property real displayRatio: ratio
                        Behavior on displayRatio {
                            enabled: !focusKbdSliderMouse.pressed
                            NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: focusKbdSliderMouse.containsMouse || focusKbdSliderMouse.pressed ? 7 : 6
                            radius: height / 2
                            color: Theme.sliderTrack
                            clip: true

                            Rectangle {
                                width: parent.width * focusKbdTrack.displayRatio
                                height: parent.height
                                radius: parent.radius
                                color: Theme.tertiary
                            }
                        }

                        MouseArea {
                            id: focusKbdSliderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            function apply(xPos: real): void {
                                const frac = Math.max(0, Math.min(1, xPos / Math.max(1, focusKbdTrack.width)));
                                ProfileService.setKbdBacklight(Math.round(frac * ProfileService.kbdMax));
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
                                kbdFocusView.handleKbdWheel(event);
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        width: 40
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: ProfileService.kbdLabel
                        textFormat: Text.PlainText
                        color: ProfileService.kbdLevel > 0 ? Theme.foreground : Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.smallFontSize + 1
                        font.weight: Font.DemiBold
                    }
                }
            }

            // 5) NOTIFICATION TOAST PILL (strictly 36px height, capped at bar's current width!)
            NotificationToast {
                id: toastPill
                anchors.fill: parent
                visible: root.displayedFocusKind === "toast"
                incoming: root.cachedToast
            }
        }

        // === EXPANDED MODAL PANELS (every panel capped strictly to barMaxWidth = bar's current width!) ===
        Loader {
            id: launcherLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.launcherWidth)
            height: Settings.launcherHeight
            enabled: root.activeMode === "launcher"
            active: root.activeMode === "launcher" || (root.modeMorphing && root.lastModalMode === "launcher")
            opacity: root.activeMode === "launcher" ? 1 : 0
            scale: root.activeMode === "launcher" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: AppLauncher {}
        }

        Loader {
            id: historyLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.notificationHistoryWidth)
            height: item ? item.desiredHeight : 220
            enabled: root.activeMode === "notifications"
            active: root.activeMode === "notifications" || (root.modeMorphing && root.lastModalMode === "notifications")
            opacity: root.activeMode === "notifications" ? 1 : 0
            scale: root.activeMode === "notifications" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: NotificationHistory {}
        }

        Loader {
            id: powerLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.powerMenuWidth)
            height: Settings.powerMenuHeight
            enabled: root.activeMode === "power"
            active: root.activeMode === "power" || (root.modeMorphing && root.lastModalMode === "power")
            opacity: root.activeMode === "power" ? 1 : 0
            scale: root.activeMode === "power" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: PowerMenu {}
        }

        Loader {
            id: captureLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.captureWidth)
            height: Settings.captureHeight
            enabled: root.activeMode === "capture"
            active: root.activeMode === "capture" || (root.modeMorphing && root.lastModalMode === "capture")
            opacity: root.activeMode === "capture" ? 1 : 0
            scale: root.activeMode === "capture" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: CapturePanel {}
        }

        Loader {
            id: clipboardLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.clipboardWidth)
            height: Settings.clipboardHeight
            enabled: root.activeMode === "clipboard"
            active: root.activeMode === "clipboard" || (root.modeMorphing && root.lastModalMode === "clipboard")
            opacity: root.activeMode === "clipboard" ? 1 : 0
            scale: root.activeMode === "clipboard" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: ClipboardPanel {}
        }

        Loader {
            id: calculatorLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.calculatorWidth)
            height: Settings.calculatorHeight
            enabled: root.activeMode === "calculator"
            active: root.activeMode === "calculator" || (root.modeMorphing && root.lastModalMode === "calculator")
            opacity: root.activeMode === "calculator" ? 1 : 0
            scale: root.activeMode === "calculator" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: CalculatorPanel {}
        }

        Loader {
            id: mediaLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.mediaWidth)
            height: item ? item.desiredHeight : Settings.mediaHeight
            enabled: root.activeMode === "media"
            active: root.activeMode === "media" || (root.modeMorphing && root.lastModalMode === "media")
            opacity: root.activeMode === "media" ? 1 : 0
            scale: root.activeMode === "media" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: MediaPanel {}
        }

        Loader {
            id: calendarLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.calendarWidth)
            height: Settings.calendarHeight
            enabled: root.activeMode === "calendar"
            active: root.activeMode === "calendar" || (root.modeMorphing && root.lastModalMode === "calendar")
            opacity: root.activeMode === "calendar" ? 1 : 0
            scale: root.activeMode === "calendar" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: CalendarPanel {}
        }

        Loader {
            id: weatherLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.weatherWidth)
            height: item ? item.desiredHeight : Settings.weatherHeight
            enabled: root.activeMode === "weather"
            active: root.activeMode === "weather" || (root.modeMorphing && root.lastModalMode === "weather")
            opacity: root.activeMode === "weather" ? 1 : 0
            scale: root.activeMode === "weather" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: WeatherPanel {}
        }

        Loader {
            id: timerLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.timerWidth)
            height: item ? item.desiredHeight : Settings.timerHeight
            enabled: root.activeMode === "timer"
            active: root.activeMode === "timer" || (root.modeMorphing && root.lastModalMode === "timer")
            opacity: root.activeMode === "timer" ? 1 : 0
            scale: root.activeMode === "timer" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: TimerScreenTimePanel {}
        }

        Loader {
            id: perfLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.perfPanelWidth)
            height: Settings.perfPanelHeight
            enabled: root.activeMode === "perf"
            active: root.activeMode === "perf" || (root.modeMorphing && root.lastModalMode === "perf")
            opacity: root.activeMode === "perf" ? 1 : 0
            scale: root.activeMode === "perf" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: PerformancePanel {}
        }

        Loader {
            id: controlsLoader
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.barMaxWidth, Settings.controlCenterWidth)
            height: item ? item.desiredHeight : Settings.controlCenterHeight
            enabled: root.activeMode === "controls"
            active: root.activeMode === "controls" || (root.modeMorphing && root.lastModalMode === "controls")
            opacity: root.activeMode === "controls" ? 1 : 0
            scale: root.activeMode === "controls" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuart } }
            sourceComponent: ControlCenterPanel {}
        }
    }
}
