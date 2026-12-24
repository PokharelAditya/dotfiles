pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../.."
import "../widgets"

// Expanded "Studio Deck" Media Panel:
// - GPU-blurred ambient album-art wash (reuses the single loaded cover texture)
// - Tactile album sleeve + peeking spinning vinyl record + animated tonearm
// - Bass-reactive aura around the deck & play control (zero extra processes/timers)
// - Interactive SoundCloud-style 25-bar mirrored spectrum waveform + scrub tooltip
// - Full deduplicated MPRIS switcher, transport dock, per-app PipeWire volume, shortcuts
FocusScope {
    id: root

    property real displayPosition: MediaService.activePlayer?.position ?? 0
    property bool seekingDrag: false
    property real scrubHoverX: 0
    property var appVolWheelState: ({ acc: 0 })

    readonly property MprisPlayer player: MediaService.activePlayer
    readonly property bool isPlayingPanel: MediaService.panelIsPlaying
    readonly property bool hasSeekBar: MediaService.hasMedia && !!player?.lengthSupported && (player?.length ?? 0) > 0
    readonly property real seekLength: Math.max(1, player?.length ?? 1)
    readonly property real seekRatio: hasSeekBar ? Math.max(0, Math.min(1, displayPosition / seekLength)) : 0
    readonly property bool hasAppVolume: MediaService.hasMedia && MediaService.hasAppVolume
    readonly property bool hasRateControl: !!player && ((player.maxRate || 1.0) - (player.minRate || 1.0) > 0.01)
    readonly property bool showSpectrum: MediaService.hasMedia && MediaService.visualizerEnabled
    readonly property real bassEnergy: (MediaService.isPlaying && MediaService.visualizerEnabled)
        ? Math.min(1.0, ((MediaService.cavaBars[0] || 0) + (MediaService.cavaBars[1] || 0)) / 185.0)
        : 0.0
    readonly property real desiredHeight: Math.ceil(mainCol.implicitHeight + 32)
    readonly property int spectrumBarCount: 25

    function spectrumLevel(barIdx: int): real {
        const bars = MediaService.cavaBars;
        if (!bars || bars.length < 8)
            return 0;
        const center = (spectrumBarCount - 1) / 2.0;
        const dist = Math.abs(barIdx - center) / center; // 0 = center (bass), 1 = edges (treble)
        const pos = dist * 7.0;
        const i0 = Math.min(7, Math.floor(pos));
        const i1 = Math.min(7, i0 + 1);
        const frac = pos - i0;
        const raw = (bars[i0] || 0) * (1 - frac) + (bars[i1] || 0) * frac;
        const arch = 1.0 - dist * 0.24;
        return Math.max(0, Math.min(100, raw * arch));
    }

    function formatRemaining(pos: real, len: real): string {
        if (!len || len <= 0)
            return "";
        const rem = Math.max(0, len - pos);
        return "-" + MediaService.formatTime(rem);
    }

    Component.onCompleted: forceActiveFocus()

    Keys.onPressed: event => {
        const step = Keybinds.scroll.volume.mouseStep;
        const seek = Keybinds.scroll.media.seekStepSec;
        if (Keybinds.matches("media", "nextPlayer", event)) {
            MediaService.selectNextPlayer();
            event.accepted = true;
        } else if (Keybinds.matches("media", "prevPlayer", event)) {
            MediaService.selectPrevPlayer();
            event.accepted = true;
        } else if (Keybinds.matches("media", "volumeUp", event)) {
            MediaService.adjustActiveAppVolumeBy(step);
            event.accepted = true;
        } else if (Keybinds.matches("media", "volumeDown", event)) {
            MediaService.adjustActiveAppVolumeBy(-step);
            event.accepted = true;
        } else if (Keybinds.matches("media", "playPause", event)) {
            MediaService.togglePlaying();
            event.accepted = true;
        } else if (Keybinds.matches("media", "nextTrack", event)) {
            MediaService.next();
            event.accepted = true;
        } else if (Keybinds.matches("media", "prevTrack", event)) {
            MediaService.previous();
            event.accepted = true;
        } else if (Keybinds.matches("media", "shuffle", event)) {
            MediaService.toggleShuffle();
            event.accepted = true;
        } else if (Keybinds.matches("media", "repeat", event)) {
            MediaService.cycleLoopState();
            event.accepted = true;
        } else if (Keybinds.matches("media", "stop", event)) {
            MediaService.stopPlayer();
            event.accepted = true;
        } else if (Keybinds.matches("media", "seekBack", event)) {
            MediaService.seekBy(-seek);
            root.displayPosition = Math.max(0, root.displayPosition - seek);
            event.accepted = true;
        } else if (Keybinds.matches("media", "seekForward", event)) {
            MediaService.seekBy(seek);
            root.displayPosition = Math.min(root.player?.length || (root.displayPosition + seek), root.displayPosition + seek);
            event.accepted = true;
        } else if (Keybinds.isClose("media", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    // Smooth seek-bar ticker ONLY while this panel is open and playing
    Timer {
        interval: 500
        repeat: true
        running: !!root.player?.isPlaying && !root.seekingDrag
        onTriggered: {
            if (root.player)
                root.displayPosition = root.player.position;
        }
    }

    Connections {
        target: MediaService
        function onActivePlayerChanged(): void {
            root.displayPosition = MediaService.activePlayer?.position ?? 0;
            trackChangeAnim.restart();
        }
        function onPanelTrackTitleChanged(): void {
            root.displayPosition = MediaService.activePlayer?.position ?? 0;
            trackChangeAnim.restart();
        }
        function onPanelTrackArtUrlChanged(): void {
            trackChangeAnim.restart();
        }
    }

    // === LAYER 1: Ambient GPU-Blurred Album-Art Backdrop (reuses loaded bigArt texture!) ===
    Item {
        id: ambientBackdrop
        anchors.fill: parent
        visible: MediaService.hasMedia && bigArt.status === Image.Ready
        opacity: visible ? 1 : 0
        clip: true
        z: 0

        Behavior on opacity {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        MultiEffect {
            anchors.fill: parent
            anchors.margins: -18
            source: bigArt
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            blurMultiplier: 1.35
            saturation: 0.65
            brightness: -0.22
            contrast: 0.08
            opacity: 0.34 + root.bassEnergy * 0.14

            Behavior on opacity {
                NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
            }
        }

        // Diagonal vignette so foreground glass & typography stay razor sharp
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.alpha(Theme.background, 0.22) }
                GradientStop { position: 0.55; color: Qt.alpha(Theme.background, 0.58) }
                GradientStop { position: 1.0; color: Qt.alpha(Theme.background, 0.86) }
            }
        }
    }

    // Subtle radial bass-reactive corner glow (pure rectangle gradient, zero blur pass)
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: -30
        anchors.topMargin: -10
        width: 240
        height: 240
        radius: 120
        visible: MediaService.hasMedia
        color: Theme.accent
        opacity: 0.05 + root.bassEnergy * 0.13
        scale: 0.92 + root.bassEnergy * 0.22
        z: 0

        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
    }

    // Sheen sweep across the top edge on track change
    Rectangle {
        id: trackSheen
        y: 0
        x: -width
        width: 120
        height: parent.height
        opacity: 0
        rotation: 16
        z: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.transparent }
            GradientStop { position: 0.5; color: Qt.alpha(Theme.foreground, 0.10) }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    ParallelAnimation {
        id: trackChangeAnim
        SequentialAnimation {
            NumberAnimation { target: sleeveBox; property: "scale"; to: 0.91; duration: 95; easing.type: Easing.InCubic }
            NumberAnimation { target: sleeveBox; property: "scale"; to: 1.0; duration: 390; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
        }
        SequentialAnimation {
            NumberAnimation { target: metaColumn; property: "opacity"; to: 0.25; duration: 90; easing.type: Easing.InQuad }
            NumberAnimation { target: metaColumn; property: "opacity"; to: 1.0; duration: 260; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PropertyAction { target: trackSheen; property: "x"; value: -140 }
            PropertyAction { target: trackSheen; property: "opacity"; value: 0.85 }
            NumberAnimation { target: trackSheen; property: "x"; to: root.width + 140; duration: 580; easing.type: Easing.OutCubic }
            PropertyAction { target: trackSheen; property: "opacity"; value: 0 }
        }
    }

    Column {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 16
        spacing: 14
        z: 2

        // === LAYER 2: Slim Player Switcher Pills + Raise / Quit / Viz ===
        Item {
            visible: MediaService.hasMedia
            width: parent.width
            height: 28

            Flickable {
                id: playerFlick
                anchors.left: parent.left
                anchors.right: topRightBtns.left
                anchors.rightMargin: 8
                height: 28
                contentWidth: playerRow.implicitWidth
                clip: true
                flickableDirection: Flickable.HorizontalFlick

                TouchpadScrollBoost { horizontal: true }

                Row {
                    id: playerRow
                    spacing: 6

                    Repeater {
                        model: MediaService.players

                        Rectangle {
                            id: playerPill
                            required property MprisPlayer modelData
                            required property int index
                            readonly property bool active: MediaService.activePlayer === modelData
                            width: pRow.implicitWidth + 16
                            height: 26
                            radius: 13
                            color: active ? Qt.alpha(Theme.accent, 0.22) : pMouse.containsMouse ? Theme.hover : Qt.alpha(Theme.foreground, 0.08)
                            border.width: 1
                            border.color: active ? Qt.alpha(Theme.accent, 0.52) : Qt.alpha(Theme.foreground, 0.10)

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            Row {
                                id: pRow
                                anchors.centerIn: parent
                                spacing: 6

                                // Live mini 3-bar equalizer dot for playing player, static dot otherwise
                                Item {
                                    width: 10
                                    height: 10
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        visible: !playerPill.modelData.isPlaying
                                        anchors.centerIn: parent
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: Theme.subtle
                                    }

                                    Row {
                                        visible: playerPill.modelData.isPlaying
                                        anchors.centerIn: parent
                                        spacing: 1.5
                                        height: 10

                                        Repeater {
                                            model: 3
                                            Rectangle {
                                                required property int index
                                                width: 2
                                                height: 4 + ((MediaService.cavaBars[index * 2] || 20) / 100.0) * 6
                                                radius: 1
                                                anchors.bottom: parent.bottom
                                                color: Theme.accent
                                                Behavior on height { NumberAnimation { duration: 75 } }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: playerPill.modelData.identity || "Player"
                                    textFormat: Text.PlainText
                                    color: playerPill.active ? Theme.foreground : Theme.muted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: playerPill.active ? Font.DemiBold : Font.Normal
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: pMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.selectPlayer(playerPill.index)
                            }
                        }
                    }
                }
            }

            Row {
                id: topRightBtns
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Raise / Focus Player Window
                Rectangle {
                    visible: !!root.player?.canRaise
                    width: 26; height: 26; radius: 13
                    color: raiseMouse.containsMouse ? Theme.hover : Qt.alpha(Theme.foreground, 0.08)
                    border.width: 1
                    border.color: raiseMouse.containsMouse ? Theme.borderStrong : Qt.alpha(Theme.foreground, 0.12)
                    Behavior on color { ColorAnimation { duration: 130 } }
                    Text { anchors.centerIn: parent; text: "󰖯"; color: raiseMouse.containsMouse ? Theme.accent : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea {
                        id: raiseMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.raisePlayer()
                    }
                }

                // Quit Player App
                Rectangle {
                    visible: !!root.player?.canQuit
                    width: 26; height: 26; radius: 13
                    color: quitMouse.containsMouse ? Theme.dangerSurface : Qt.alpha(Theme.foreground, 0.08)
                    border.width: 1
                    border.color: quitMouse.containsMouse ? Theme.dangerBorder : Qt.alpha(Theme.foreground, 0.12)
                    Behavior on color { ColorAnimation { duration: 130 } }
                    Text { anchors.centerIn: parent; text: "󰐥"; color: quitMouse.containsMouse ? Theme.critical : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 12 }
                    MouseArea {
                        id: quitMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.quitPlayer()
                    }
                }

                // Visualizer Toggle (only visible when playing)
                Rectangle {
                    visible: MediaService.isPlaying
                    width: vizRow.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: StateStore.visualizerEnabled ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.foreground, 0.08)
                    border.width: 1
                    border.color: StateStore.visualizerEnabled ? Qt.alpha(Theme.accent, 0.50) : Qt.alpha(Theme.foreground, 0.12)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Row {
                        id: vizRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰺢"; color: StateStore.visualizerEnabled ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 13 }
                        Text { text: "Viz"; color: StateStore.visualizerEnabled ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StateStore.toggleVisualizer()
                    }
                }
            }
        }

        // === COMPACT EMPTY STATE ===
        Item {
            visible: !MediaService.hasMedia
            width: parent.width
            height: 112

            Rectangle {
                anchors.centerIn: parent
                width: 66
                height: 66
                radius: 33
                color: Qt.alpha(Theme.foreground, 0.05)
                border.width: 1
                border.color: Qt.alpha(Theme.foreground, 0.10)
            }

            Column {
                anchors.centerIn: parent
                spacing: 6
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰎊"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 26
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No active media players"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize
                }
            }
        }

        // === LAYER 3: Centerpiece Vinyl Deck + Album Sleeve + Metadata ===
        Item {
            visible: MediaService.hasMedia
            width: parent.width
            height: 128

            // Tactile Deck: Sleeve on left + Vinyl peeking out to right when playing + Tonearm
            Item {
                id: deckContainer
                x: 0
                y: 4
                width: 172
                height: 120

                // Soft bass-reactive halo behind the vinyl record
                Rectangle {
                    x: vinylDisc.x - 6
                    y: vinylDisc.y - 6
                    width: vinylDisc.width + 12
                    height: vinylDisc.height + 12
                    radius: width / 2
                    color: Theme.accent
                    opacity: root.isPlayingPanel ? (0.08 + root.bassEnergy * 0.24) : 0
                    scale: 0.94 + root.bassEnergy * 0.10

                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                }

                // Spinning Vinyl Disc (slides out when playing, tucks behind sleeve when paused!)
                Item {
                    id: vinylDisc
                    x: root.isPlayingPanel ? 58 : 26
                    y: 6
                    width: 108
                    height: 108
                    transformOrigin: Item.Center

                    Behavior on x {
                        NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                    }

                    // Rotating grooves & label group
                    Item {
                        anchors.fill: parent
                        transformOrigin: Item.Center

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 7200
                            loops: Animation.Infinite
                            running: true
                            paused: !root.isPlayingPanel || !root.visible
                        }

                        // Disc body
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "#0e0d11"
                            border.width: 1
                            border.color: Qt.alpha(Theme.foreground, 0.20)
                        }

                        // Anisotropic specular sheen wedges (rotates cleanly to sell vinyl motion)
                        Rectangle {
                            anchors.centerIn: parent
                            width: 102
                            height: 18
                            radius: 9
                            rotation: 38
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.transparent }
                                GradientStop { position: 0.18; color: Qt.alpha("#ffffff", 0.07) }
                                GradientStop { position: 0.5; color: Theme.transparent }
                                GradientStop { position: 0.82; color: Qt.alpha("#ffffff", 0.07) }
                                GradientStop { position: 1.0; color: Theme.transparent }
                            }
                        }

                        // Concentric vinyl grooves
                        Repeater {
                            model: [96, 84, 72, 60, 48]
                            Rectangle {
                                required property int modelData
                                anchors.centerIn: parent
                                width: modelData
                                height: modelData
                                radius: modelData / 2
                                color: Theme.transparent
                                border.width: 1
                                border.color: Qt.alpha("#ffffff", 0.065)
                            }
                        }

                        // Center record label (tinted accent + tiny ring)
                        Rectangle {
                            anchors.centerIn: parent
                            width: 38
                            height: 38
                            radius: 19
                            color: Theme.accentDim
                            border.width: 1.5
                            border.color: Qt.alpha(Theme.accent, 0.72)

                            Rectangle {
                                anchors.centerIn: parent
                                width: 22
                                height: 22
                                radius: 11
                                color: Qt.alpha(Theme.accent, 0.40)
                            }

                            // Spindle notch for obvious spin feel
                            Rectangle {
                                x: parent.width / 2 - 2
                                y: 4
                                width: 4
                                height: 4
                                radius: 2
                                color: Theme.foreground
                                opacity: 0.65
                            }

                            // Center spindle hole
                            Rectangle {
                                anchors.centerIn: parent
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.background
                                border.width: 1
                                border.color: Qt.alpha(Theme.foreground, 0.35)
                            }
                        }
                    }
                }

                // Minimalist Tonearm (pivots onto vinyl when playing, lifts away when paused)
                Item {
                    id: tonearm
                    x: 158
                    y: 2
                    width: 14
                    height: 14
                    z: 2
                    rotation: root.isPlayingPanel ? 25 : -10
                    transformOrigin: Item.Center

                    Behavior on rotation {
                        NumberAnimation { duration: 480; easing.type: Easing.OutCubic }
                    }

                    // Arm shaft
                    Rectangle {
                        x: 5.5
                        y: 6
                        width: 3
                        height: 52
                        radius: 1.5
                        color: Qt.alpha(Theme.foreground, 0.62)
                    }

                    // Headshell cartridge
                    Rectangle {
                        x: 4
                        y: 50
                        width: 6
                        height: 11
                        radius: 2
                        rotation: 12
                        color: Theme.accent
                    }

                    // Pivot base cap
                    Rectangle {
                        anchors.centerIn: parent
                        width: 13
                        height: 13
                        radius: 6.5
                        color: Theme.surfaceHigh
                        border.width: 1.5
                        border.color: Qt.alpha(Theme.foreground, 0.55)

                        Rectangle {
                            anchors.centerIn: parent
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.isPlayingPanel ? Theme.accent : Theme.subtle
                        }
                    }
                }

                // Album Sleeve shadow plate
                Rectangle {
                    x: sleeveBox.x + 2
                    y: sleeveBox.y + 6
                    width: sleeveBox.width
                    height: sleeveBox.height
                    radius: 16
                    color: Qt.alpha(Theme.black, 0.45)
                    z: 3
                }

                // Album Cover Sleeve
                ClippingRectangle {
                    id: sleeveBox
                    x: 0
                    y: 2
                    width: 116
                    height: 116
                    radius: 15
                    color: Qt.alpha(Theme.surfaceHigh, 0.90)
                    border.width: 1
                    border.color: Qt.alpha(Theme.foreground, 0.20)
                    z: 4

                    Image {
                        id: bigArt
                        anchors.fill: parent
                        source: MediaService.panelTrackArtUrl
                        sourceSize: Qt.size(232, 232)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: bigArt.status !== Image.Ready
                        text: "󰎈"
                        color: Theme.accent
                        font.family: Theme.iconFont
                        font.pixelSize: 40
                    }

                    // Subtle glossy sleeve top-edge highlight
                    Rectangle {
                        anchors.fill: parent
                        radius: 15
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: Qt.alpha("#ffffff", 0.14) }
                            GradientStop { position: 0.28; color: Theme.transparent }
                            GradientStop { position: 1.0; color: Qt.alpha("#000000", 0.18) }
                        }
                    }
                }
            }

            // Track Metadata Column
            Column {
                id: metaColumn
                anchors.left: deckContainer.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                // Eyebrow status row + clickable playback speed chip
                Row {
                    spacing: 6

                    Rectangle {
                        height: 20
                        width: statusRow.implicitWidth + 12
                        radius: 10
                        color: root.isPlayingPanel ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.foreground, 0.09)
                        border.width: 1
                        border.color: root.isPlayingPanel ? Qt.alpha(Theme.accent, 0.45) : Qt.alpha(Theme.foreground, 0.10)

                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 5

                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.isPlayingPanel ? Theme.accent : Theme.subtle

                                SequentialAnimation on opacity {
                                    running: root.isPlayingPanel && root.visible
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                text: root.isPlayingPanel
                                    ? "NOW PLAYING"
                                    : (root.player?.playbackState === MprisPlaybackState.Stopped ? "STOPPED" : "PAUSED")
                                color: root.isPlayingPanel ? Theme.accent : Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 0.6
                            }
                        }
                    }

                    // Rate badge (only when player supports speed control)
                    Rectangle {
                        visible: root.hasRateControl
                        height: 20
                        width: rateLbl.implicitWidth + 12
                        radius: 10
                        color: rateMouse.containsMouse ? Theme.hover : Qt.alpha(Theme.foreground, 0.09)
                        border.width: 1
                        border.color: Math.abs((root.player?.rate || 1.0) - 1.0) > 0.05 ? Theme.borderStrong : Qt.alpha(Theme.foreground, 0.12)

                        Text {
                            id: rateLbl
                            anchors.centerIn: parent
                            text: (root.player?.rate || 1.0).toFixed(2).replace(/\.00$/, ".0") + "x"
                            color: Math.abs((root.player?.rate || 1.0) - 1.0) > 0.05 ? Theme.accent : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: rateMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MediaService.cycleRate()
                        }
                    }
                }

                // Track Title (gentle ping-pong marquee when overflowing & playing!)
                Item {
                    id: titleClip
                    width: parent.width
                    height: titleText.implicitHeight
                    clip: true

                    readonly property bool overflows: titleText.implicitWidth > width
                    property real scrollX: 0

                    Connections {
                        target: MediaService
                        function onPanelTrackTitleChanged(): void {
                            titleClip.scrollX = 0;
                        }
                    }

                    SequentialAnimation on scrollX {
                        running: root.isPlayingPanel && root.visible && titleClip.overflows
                        loops: Animation.Infinite
                        PauseAnimation { duration: 1800 }
                        NumberAnimation {
                            to: Math.max(0, titleText.implicitWidth - titleClip.width + 8)
                            duration: Math.max(1800, Math.round((titleText.implicitWidth - titleClip.width) * 28))
                            easing.type: Easing.InOutSine
                        }
                        PauseAnimation { duration: 1400 }
                        NumberAnimation {
                            to: 0
                            duration: Math.max(1400, Math.round((titleText.implicitWidth - titleClip.width) * 20))
                            easing.type: Easing.InOutSine
                        }
                    }

                    Text {
                        id: titleText
                        x: (root.isPlayingPanel && titleClip.overflows) ? -titleClip.scrollX : 0
                        width: (root.isPlayingPanel && titleClip.overflows) ? implicitWidth : titleClip.width
                        text: MediaService.panelTrackTitle || "Unknown Title"
                        textFormat: Text.PlainText
                        elide: (root.isPlayingPanel && titleClip.overflows) ? Text.ElideNone : Text.ElideRight
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.Bold
                    }
                }

                // Artist
                Text {
                    width: parent.width
                    visible: MediaService.panelTrackArtist !== ""
                    text: MediaService.panelTrackArtist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Qt.alpha(Theme.foreground, 0.80)
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                // Album
                Text {
                    width: parent.width
                    visible: MediaService.panelTrackAlbum !== ""
                    text: MediaService.panelTrackAlbum
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        // === LAYER 4: SoundCloud-Style Mirrored Interactive Spectrum Seekbar ===
        // When Viz is ON: 25 symmetric capsule bars interpolated from Cava's 8 bands;
        // bars left of playhead glow in Theme.accent and dragging anywhere scrubs!
        // When Viz is OFF: sleek classic seek bar takes its place cleanly.
        Column {
            visible: root.showSpectrum || root.hasSeekBar
            width: parent.width
            spacing: 4

            Item {
                id: seekStage
                width: parent.width
                height: root.showSpectrum ? 42 : 18

                readonly property bool interactive: root.hasSeekBar && !!root.player?.canSeek
                readonly property bool hovering: stageMouse.containsMouse || stageMouse.pressed

                // Subtle center baseline behind spectrum
                Rectangle {
                    visible: root.showSpectrum
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: Qt.alpha(Theme.foreground, 0.10)
                }

                // 25-bar mirrored spectrum waveform (SoundCloud progress coloring!)
                Row {
                    id: spectrumRow
                    visible: root.showSpectrum
                    anchors.fill: parent
                    spacing: 4

                    readonly property real barW: Math.max(3, (width - (root.spectrumBarCount - 1) * spacing) / root.spectrumBarCount)

                    Repeater {
                        model: root.spectrumBarCount

                        Item {
                            required property int index
                            width: spectrumRow.barW
                            height: parent.height

                            readonly property real barRatio: (index + 0.5) / root.spectrumBarCount
                            readonly property bool played: !root.hasSeekBar || barRatio <= root.seekRatio
                            readonly property real level: root.spectrumLevel(index)
                            readonly property real idleH: {
                                // Subtle musical wave contour when paused or silent so the stage always looks styled
                                const phase = (index / (root.spectrumBarCount - 1)) * Math.PI * 2;
                                return 5 + Math.abs(Math.sin(phase * 1.5 + 0.6)) * 6;
                            }
                            readonly property real targetH: root.isPlayingPanel
                                ? Math.max(4, Math.min(parent.height - 2, 4 + (level / 100.0) * (parent.height - 6)))
                                : idleH

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width
                                height: parent.targetH
                                radius: width / 2
                                color: parent.played
                                    ? Qt.lighter(Theme.accent, 1.0 + (parent.level / 260.0))
                                    : Qt.alpha(Theme.foreground, seekStage.hovering ? 0.30 : 0.20)
                                opacity: parent.played
                                    ? (0.78 + Math.min(0.22, parent.level / 250.0))
                                    : 1.0

                                Behavior on height {
                                    NumberAnimation { duration: 72; easing.type: Easing.OutQuad }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: 110 }
                                }
                            }
                        }
                    }
                }

                // Classic slim progress bar fallback when visualizer is OFF
                Rectangle {
                    visible: !root.showSpectrum && root.hasSeekBar
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekStage.hovering ? 7 : 5
                    radius: height / 2
                    color: Theme.sliderTrack
                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: parent.width * root.seekRatio
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }
                }

                // Playhead needle / knob
                Rectangle {
                    visible: root.hasSeekBar && (root.showSpectrum || seekStage.hovering)
                    x: Math.max(0, Math.min(parent.width - width, parent.width * root.seekRatio - width / 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.showSpectrum ? (seekStage.hovering ? 3 : 2) : 13
                    height: root.showSpectrum ? (seekStage.hovering ? 40 : 30) : 13
                    radius: width / 2
                    color: Theme.foreground
                    opacity: seekStage.hovering ? 1.0 : 0.72
                    Behavior on opacity { NumberAnimation { duration: 130 } }
                    Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }

                // Floating scrub-time tooltip pill while hovering/dragging seek stage
                Rectangle {
                    visible: seekStage.interactive && seekStage.hovering
                    z: 6
                    width: hoverTimeText.implicitWidth + 12
                    height: 18
                    radius: 9
                    y: root.showSpectrum ? -16 : -20
                    x: Math.max(0, Math.min(parent.width - width, root.scrubHoverX - width / 2))
                    color: Theme.popup
                    border.width: 1
                    border.color: Theme.borderStrong

                    Text {
                        id: hoverTimeText
                        anchors.centerIn: parent
                        text: MediaService.formatTime(
                            Math.max(0, Math.min(1, root.scrubHoverX / Math.max(1, seekStage.width))) * root.seekLength
                        )
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: stageMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: seekStage.interactive
                    cursorShape: Qt.PointingHandCursor

                    function seekToX(xPos: real, commit: bool): void {
                        const clamped = Math.max(0, Math.min(seekStage.width, xPos));
                        root.scrubHoverX = clamped;
                        const target = (clamped / Math.max(1, seekStage.width)) * root.seekLength;
                        root.displayPosition = target;
                        if (commit && root.player?.canSeek)
                            root.player.position = target;
                    }

                    onEntered: {
                        root.scrubHoverX = Math.max(0, Math.min(seekStage.width, mouseX));
                    }
                    onPressed: event => {
                        root.seekingDrag = true;
                        seekToX(event.x, false);
                    }
                    onPositionChanged: event => {
                        root.scrubHoverX = Math.max(0, Math.min(seekStage.width, event.x));
                        if (pressed)
                            seekToX(event.x, false);
                    }
                    onReleased: event => {
                        seekToX(event.x, true);
                        root.seekingDrag = false;
                    }
                }
            }

            // Elapsed / Remaining + Total timestamps
            Item {
                visible: root.hasSeekBar
                width: parent.width
                height: 14

                Text {
                    anchors.left: parent.left
                    text: MediaService.formatTime(root.displayPosition)
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                Text {
                    anchors.right: parent.right
                    text: root.formatRemaining(root.displayPosition, root.player?.length ?? 0)
                        + "  /  " + MediaService.formatTime(root.player?.length ?? 0)
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        // === LAYER 5: Frosted Transport Dock ===
        Rectangle {
            visible: MediaService.hasMedia
            width: parent.width
            height: 54
            radius: 18
            color: Qt.alpha(Theme.black, 0.24)
            border.width: 1
            border.color: Qt.alpha(Theme.foreground, 0.08)

            Row {
                anchors.centerIn: parent
                spacing: 8

                // Shuffle (s)
                Item {
                    visible: !!root.player?.shuffleSupported
                    width: 32; height: 36

                    Rectangle {
                        anchors.centerIn: parent
                        width: 32; height: 32; radius: 16
                        color: root.player?.shuffle ? Qt.alpha(Theme.accent, 0.20) : shufMouse.containsMouse ? Theme.hover : Theme.transparent
                        Behavior on color { ColorAnimation { duration: 130 } }
                        Text {
                            anchors.centerIn: parent
                            text: "󰒟"
                            color: root.player?.shuffle ? Theme.accent : Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                        }
                    }

                    Rectangle {
                        visible: !!root.player?.shuffle
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: 4; height: 4; radius: 2
                        color: Theme.accent
                    }

                    MouseArea {
                        id: shufMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.toggleShuffle()
                    }
                }

                // Seek -10s (h)
                Rectangle {
                    visible: !!root.player?.canSeek
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32; radius: 16
                    color: rewMouse.containsMouse ? Theme.hover : Theme.transparent
                    scale: rewMouse.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Text {
                        anchors.centerIn: parent
                        text: "󰴪"
                        color: rewMouse.containsMouse ? Theme.foreground : Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 16
                    }
                    MouseArea {
                        id: rewMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MediaService.seekBy(-10);
                            root.displayPosition = Math.max(0, root.displayPosition - 10);
                        }
                    }
                }

                // Previous (k)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    opacity: root.player?.canGoPrevious ? 1.0 : Theme.disabledOpacity
                    color: prevMouse.containsMouse && root.player?.canGoPrevious ? Theme.hover : Qt.alpha(Theme.foreground, 0.08)
                    scale: prevMouse.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Text { anchors.centerIn: parent; text: "󰒮"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 18 }
                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !!root.player?.canGoPrevious
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.previous()
                    }
                }

                // Hero Play / Pause (Space) with bass-reactive pulse halo
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    height: 44

                    Rectangle {
                        anchors.centerIn: parent
                        width: 48
                        height: 44
                        radius: 22
                        color: Theme.accent
                        opacity: root.isPlayingPanel ? (0.16 + root.bassEnergy * 0.28) : 0
                        scale: 1.02 + root.bassEnergy * 0.20
                        Behavior on opacity { NumberAnimation { duration: 100 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 40
                        radius: 20
                        opacity: root.player?.canTogglePlaying ? 1.0 : Theme.disabledOpacity
                        color: Theme.accent
                        scale: playMouse.pressed ? 0.90 : playMouse.containsMouse ? 1.05 : 1.0
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                        Text {
                            anchors.centerIn: parent
                            text: root.isPlayingPanel ? "󰏤" : "󰐊"
                            color: Theme.accentText
                            font.family: Theme.iconFont
                            font.pixelSize: 21
                        }

                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !!root.player?.canTogglePlaying
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MediaService.togglePlaying()
                        }
                    }
                }

                // Next (j)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    opacity: root.player?.canGoNext ? 1.0 : Theme.disabledOpacity
                    color: nextMouse.containsMouse && root.player?.canGoNext ? Theme.hover : Qt.alpha(Theme.foreground, 0.08)
                    scale: nextMouse.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Text { anchors.centerIn: parent; text: "󰒭"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 18 }
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !!root.player?.canGoNext
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.next()
                    }
                }

                // Seek +10s (l)
                Rectangle {
                    visible: !!root.player?.canSeek
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32; radius: 16
                    color: fwdMouse.containsMouse ? Theme.hover : Theme.transparent
                    scale: fwdMouse.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Text {
                        anchors.centerIn: parent
                        text: "󰵱"
                        color: fwdMouse.containsMouse ? Theme.foreground : Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 16
                    }
                    MouseArea {
                        id: fwdMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MediaService.seekBy(10);
                            root.displayPosition = Math.min(root.player?.length || (root.displayPosition + 10), root.displayPosition + 10);
                        }
                    }
                }

                // Stop / End media (e)
                Rectangle {
                    visible: !!root.player?.canControl
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30; radius: 15
                    color: stopMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                    scale: stopMouse.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Text {
                        anchors.centerIn: parent
                        text: "󰓛"
                        color: stopMouse.containsMouse ? Theme.critical : Theme.subtle
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: stopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.stopPlayer()
                    }
                }

                // Loop State Cycle (r): None -> Playlist -> Track
                Item {
                    id: loopBtn
                    visible: !!root.player?.loopSupported
                    readonly property int loopMode: root.player?.loopState ?? MprisLoopState.None
                    readonly property bool loopActive: loopMode !== MprisLoopState.None
                    width: 32; height: 36

                    Rectangle {
                        anchors.centerIn: parent
                        width: 32; height: 32; radius: 16
                        color: loopBtn.loopActive ? Qt.alpha(Theme.accent, 0.20) : loopMouse.containsMouse ? Theme.hover : Theme.transparent
                        Behavior on color { ColorAnimation { duration: 130 } }
                        Text {
                            anchors.centerIn: parent
                            text: loopBtn.loopMode === MprisLoopState.Track ? "󰑘" : (loopBtn.loopMode === MprisLoopState.Playlist ? "󰑖" : "󰑗")
                            color: loopBtn.loopActive ? Theme.accent : Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                        }
                    }

                    Rectangle {
                        visible: loopBtn.loopActive
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: 4; height: 4; radius: 2
                        color: Theme.accent
                    }

                    MouseArea {
                        id: loopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.cycleLoopState()
                    }
                }
            }
        }

        // === Per-App PipeWire Stream Volume Rail ===
        Row {
            visible: root.hasAppVolume
            width: parent.width
            height: 24
            spacing: 10

            Rectangle {
                width: 24
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: appMuteMouse.containsMouse ? Theme.hover : Theme.transparent

                Text {
                    anchors.centerIn: parent
                    text: (MediaService.appMuted || MediaService.appVolume === 0)
                        ? "󰸈"
                        : MediaService.appVolume < 50 ? "󰖀" : "󰕾"
                    color: (MediaService.appMuted || MediaService.appVolume === 0) ? Theme.subtle : Theme.tertiary
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                }

                MouseArea {
                    id: appMuteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaService.toggleActiveAppMute()
                }
            }

            Item {
                id: pVolTrack
                width: Math.max(60, parent.width - 80)
                height: parent.height
                anchors.verticalCenter: parent.verticalCenter

                readonly property real ratio: MediaService.appMuted ? 0 : Math.max(0, Math.min(1, MediaService.appVolume / 100.0))
                property real displayRatio: ratio
                Behavior on displayRatio {
                    enabled: !pVolMouse.pressed
                    NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: pVolMouse.containsMouse || pVolMouse.pressed ? 6 : 5
                    radius: height / 2
                    color: Theme.sliderTrack
                    Behavior on height { NumberAnimation { duration: 110 } }

                    Rectangle {
                        width: parent.width * pVolTrack.displayRatio
                        height: parent.height
                        radius: parent.radius
                        color: MediaService.appMuted ? Theme.subtle : Theme.tertiary
                    }

                    Rectangle {
                        visible: pVolMouse.containsMouse || pVolMouse.pressed
                        x: Math.max(0, Math.min(parent.width - width, parent.width * pVolTrack.displayRatio - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: Theme.foreground
                    }
                }

                MouseArea {
                    id: pVolMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function applyVol(xPos: real): void {
                        MediaService.setActiveAppVolumePercent(Math.max(0, Math.min(100, (xPos / Math.max(1, pVolTrack.width)) * 100)));
                    }
                    onPressed: event => applyVol(event.x)
                    onPositionChanged: event => {
                        if (pressed)
                            applyVol(event.x);
                    }
                    onWheel: event => {
                        const vol = Keybinds.scroll.volume;
                        const d = Desktop.consumeLevelWheel(event, root.appVolWheelState, vol.mouseStep, vol.touchpadStep, vol.touchpadThreshold);
                        if (d !== 0)
                            MediaService.adjustActiveAppVolumeBy(d);
                        event.accepted = true;
                    }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                horizontalAlignment: Text.AlignRight
                text: MediaService.appMuted ? "Mute" : (MediaService.appVolume + "%")
                color: MediaService.appMuted ? Theme.subtle : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
            }
        }
    }
}
