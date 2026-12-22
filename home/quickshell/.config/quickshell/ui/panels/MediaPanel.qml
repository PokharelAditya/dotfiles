pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../.."
import "../widgets"

// Expanded Media Panel: dynamic height, deduplicated players sorted most-recent-first,
// per-app PipeWire volume (pavucontrol-style), full MPRIS + keyboard controls.
FocusScope {
    id: root

    property real displayPosition: MediaService.activePlayer?.position ?? 0
    property bool seekingDrag: false
    property var appVolWheelState: ({ acc: 0 })

    readonly property MprisPlayer player: MediaService.activePlayer
    readonly property bool hasSeekBar: MediaService.hasMedia && !!player?.lengthSupported && (player?.length ?? 0) > 0
    readonly property bool hasAppVolume: MediaService.hasMedia && MediaService.hasAppVolume
    readonly property bool hasRateControl: !!player && ((player.maxRate || 1.0) - (player.minRate || 1.0) > 0.01)
    readonly property real desiredHeight: Math.ceil(mainCol.implicitHeight + 32)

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

    // Smooth seek-bar ticker ONLY while this panel is open and playing (zero background overhead!)
    Timer {
        interval: 1000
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
        }
        function onPanelTrackTitleChanged(): void {
            root.displayPosition = MediaService.activePlayer?.position ?? 0;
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
        spacing: 12

        // Top Row: Filtered Player Switcher Pills (Most Recent First) + Raise / Quit / Viz Toggle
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
                            required property MprisPlayer modelData
                            required property int index
                            readonly property bool active: MediaService.activePlayer === modelData
                            width: pRow.implicitWidth + 16
                            height: 26
                            radius: 13
                            color: active ? Theme.chipActive : Theme.chipSurface
                            border.width: 1
                            border.color: active ? Theme.borderStrong : Theme.transparent

                            Row {
                                id: pRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: modelData.isPlaying ? Theme.accent : Theme.subtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: modelData.identity || "Player"
                                    textFormat: Text.PlainText
                                    color: active ? Theme.foreground : Theme.muted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.selectPlayer(index)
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

                // Raise / Focus Player Window (when supported by MPRIS player)
                Rectangle {
                    visible: !!root.player?.canRaise
                    width: 26; height: 26; radius: 13
                    color: raiseMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "󰖯"; color: raiseMouse.containsMouse ? Theme.accent : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea {
                        id: raiseMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.raisePlayer()
                    }
                }

                // Quit Player App (when supported by MPRIS player)
                Rectangle {
                    visible: !!root.player?.canQuit
                    width: 26; height: 26; radius: 13
                    color: quitMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface
                    border.width: 1
                    border.color: quitMouse.containsMouse ? Theme.dangerBorder : Theme.border
                    Text { anchors.centerIn: parent; text: "󰐥"; color: quitMouse.containsMouse ? Theme.critical : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 12 }
                    MouseArea {
                        id: quitMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.quitPlayer()
                    }
                }

                // Visualizer toggle: visible ONLY when media is actively playing; text stays "Viz" (color indicates on/off!)
                Rectangle {
                    id: vizToggle
                    visible: MediaService.isPlaying
                    width: vizRow.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: StateStore.visualizerEnabled ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.visualizerEnabled ? Theme.borderStrong : Theme.border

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

        // Compact Empty State (no Viz option shown when no media!)
        Item {
            visible: !MediaService.hasMedia
            width: parent.width
            height: 82

            Column {
                anchors.centerIn: parent
                spacing: 4
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰎊"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 24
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

        // Main Player Card: Art + Metadata
        Row {
            visible: MediaService.hasMedia
            width: parent.width
            spacing: 14

            // Album Art
            ClippingRectangle {
                width: 84
                height: 84
                radius: 16
                color: Theme.chipSurface
                border.width: 1
                border.color: Theme.border

                Image {
                    id: bigArt
                    anchors.fill: parent
                    source: MediaService.panelTrackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: bigArt.status !== Image.Ready
                    text: "󰎈"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 32
                }
            }

            // Metadata
            Column {
                width: parent.width - 98
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Text {
                    width: parent.width
                    text: MediaService.panelTrackTitle || "Unknown Title"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                Text {
                    width: parent.width
                    visible: MediaService.panelTrackArtist !== ""
                    text: MediaService.panelTrackArtist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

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

                // Playback state + speed badge row
                Row {
                    spacing: 6
                    topPadding: 3

                    Rectangle {
                        height: 20
                        width: stateLbl.implicitWidth + 12
                        radius: 10
                        color: MediaService.panelIsPlaying ? Theme.chipActive : Theme.chipSurface

                        Text {
                            id: stateLbl
                            anchors.centerIn: parent
                            text: MediaService.panelIsPlaying ? "Playing" : (root.player?.playbackState === MprisPlaybackState.Stopped ? "Stopped" : "Paused")
                            color: MediaService.panelIsPlaying ? Theme.accent : Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    // Playback Rate button (when player supports rate changes)
                    Rectangle {
                        visible: root.hasRateControl
                        height: 20
                        width: rateLbl.implicitWidth + 12
                        radius: 10
                        color: rateMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: Theme.border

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
            }
        }

        // Full MPRIS Transport Controls Bar
        Row {
            visible: MediaService.hasMedia
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            // Shuffle (s)
            Rectangle {
                visible: !!root.player?.shuffleSupported
                width: 32; height: 32; radius: 16
                color: root.player?.shuffle ? Theme.chipActive : shufMouse.containsMouse ? Theme.hover : Theme.chipSurface
                border.width: 1
                border.color: root.player?.shuffle ? Theme.borderStrong : Theme.transparent
                Text {
                    anchors.centerIn: parent
                    text: "󰒟"
                    color: root.player?.shuffle ? Theme.accent : Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                }
                MouseArea {
                    id: shufMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaService.toggleShuffle()
                }
            }

            // Seek -10s (h) — md-rewind_10 (U+F0D2A)
            Rectangle {
                visible: !!root.player?.canSeek
                width: 32; height: 32; radius: 16
                color: rewMouse.containsMouse ? Theme.hover : Theme.chipSurface
                Text {
                    anchors.centerIn: parent
                    text: "󰴪"
                    color: Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: 15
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
                width: 34; height: 34; radius: 17
                opacity: root.player?.canGoPrevious ? 1.0 : Theme.disabledOpacity
                color: prevMouse.containsMouse && root.player?.canGoPrevious ? Theme.hover : Theme.chipSurface
                Text { anchors.centerIn: parent; text: "󰒮"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 16 }
                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !!root.player?.canGoPrevious
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaService.previous()
                }
            }

            // Play / Pause (Space)
            Rectangle {
                width: 44; height: 34; radius: 17
                opacity: root.player?.canTogglePlaying ? 1.0 : Theme.disabledOpacity
                color: Theme.accent
                scale: playMouse.pressed ? Theme.pressedScale : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
                Text {
                    anchors.centerIn: parent
                    text: MediaService.panelIsPlaying ? "󰏤" : "󰐊"
                    color: Theme.accentText
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                }
                MouseArea {
                    id: playMouse
                    anchors.fill: parent
                    enabled: !!root.player?.canTogglePlaying
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaService.togglePlaying()
                }
            }

            // Stop / End media (e)
            Rectangle {
                visible: !!root.player?.canControl
                width: 32; height: 34; radius: 16
                color: stopMouse.containsMouse ? Theme.hover : Theme.chipSurface
                Text {
                    anchors.centerIn: parent
                    text: "󰓛"
                    color: stopMouse.containsMouse ? Theme.foreground : Theme.muted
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

            // Next (j)
            Rectangle {
                width: 34; height: 34; radius: 17
                opacity: root.player?.canGoNext ? 1.0 : Theme.disabledOpacity
                color: nextMouse.containsMouse && root.player?.canGoNext ? Theme.hover : Theme.chipSurface
                Text { anchors.centerIn: parent; text: "󰒭"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 16 }
                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !!root.player?.canGoNext
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaService.next()
                }
            }

            // Seek +10s (l) — md-fast_forward_10 (U+F0D71)
            Rectangle {
                visible: !!root.player?.canSeek
                width: 32; height: 32; radius: 16
                color: fwdMouse.containsMouse ? Theme.hover : Theme.chipSurface
                Text {
                    anchors.centerIn: parent
                    text: "󰵱"
                    color: Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: 15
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

            // Loop State Cycle (r): None -> Playlist -> Track
            Rectangle {
                visible: !!root.player?.loopSupported
                readonly property int loopMode: root.player?.loopState ?? MprisLoopState.None
                readonly property bool loopActive: loopMode !== MprisLoopState.None
                width: 32; height: 32; radius: 16
                color: loopActive ? Theme.chipActive : loopMouse.containsMouse ? Theme.hover : Theme.chipSurface
                border.width: 1
                border.color: loopActive ? Theme.borderStrong : Theme.transparent
                Text {
                    anchors.centerIn: parent
                    text: parent.loopMode === MprisLoopState.Track ? "󰑘" : (parent.loopMode === MprisLoopState.Playlist ? "󰑖" : "󰑗")
                    color: parent.loopActive ? Theme.accent : Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: 15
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

        // Interactive Click & Drag Seek Progress Bar
        Column {
            visible: root.hasSeekBar
            width: parent.width
            spacing: 2

            Item {
                id: seekBar
                width: parent.width
                height: 18

                readonly property real lengthSec: root.player?.length ?? 1
                readonly property real ratio: Math.max(0, Math.min(1, root.displayPosition / Math.max(1, lengthSec)))

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekMouse.containsMouse || seekMouse.pressed ? 6 : 5
                    radius: height / 2
                    color: Theme.sliderTrack

                    Rectangle {
                        width: parent.width * seekBar.ratio
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }

                    Rectangle {
                        visible: !!root.player?.canSeek && (seekMouse.containsMouse || seekMouse.pressed)
                        x: Math.max(0, Math.min(parent.width - width, parent.width * seekBar.ratio - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: Theme.foreground
                    }
                }

                MouseArea {
                    id: seekMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !!root.player?.canSeek
                    cursorShape: Qt.PointingHandCursor

                    function seekToX(xPos: real, commit: bool): void {
                        const target = Math.max(0, Math.min(seekBar.lengthSec, (xPos / Math.max(1, seekBar.width)) * seekBar.lengthSec));
                        root.displayPosition = target;
                        if (commit && root.player?.canSeek)
                            root.player.position = target;
                    }

                    onPressed: event => {
                        root.seekingDrag = true;
                        seekToX(event.x, false);
                    }
                    onPositionChanged: event => {
                        if (pressed)
                            seekToX(event.x, false);
                    }
                    onReleased: event => {
                        seekToX(event.x, true);
                        root.seekingDrag = false;
                    }
                }
            }

            Item {
                width: parent.width
                height: 14

                Text {
                    anchors.left: parent.left
                    text: MediaService.formatTime(root.displayPosition)
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    anchors.right: parent.right
                    text: MediaService.formatTime(root.player?.length ?? 0)
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        // Per-App PipeWire Stream Volume Slider (exact same per-app stream as pavucontrol!)
        // Mouse scroll = +/-5%, Touchpad horizontal (left=-/right=+) or vertical (up=+/down=-) = +/-1%
        Row {
            visible: root.hasAppVolume
            width: parent.width
            height: 24
            spacing: 10

            Rectangle {
                width: 22
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: appMuteMouse.containsMouse ? Theme.hover : Theme.transparent

                Text {
                    anchors.centerIn: parent
                    text: (MediaService.appMuted || MediaService.appVolume === 0)
                        ? "󰸈"
                        : MediaService.appVolume < 50 ? "󰖀" : "󰕾"
                    color: (MediaService.appMuted || MediaService.appVolume === 0) ? Theme.subtle : Theme.tertiary
                    font.family: Theme.iconFont
                    font.pixelSize: 14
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
                width: Math.max(60, parent.width - 78)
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
                    clip: true

                    Rectangle {
                        width: parent.width * pVolTrack.displayRatio
                        height: parent.height
                        radius: parent.radius
                        color: MediaService.appMuted ? Theme.subtle : Theme.tertiary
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
