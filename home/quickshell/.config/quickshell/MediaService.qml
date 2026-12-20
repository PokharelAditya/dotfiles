pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Zero-polling native MPRIS media controller + battery-friendly on-demand Cava visualizer.
// Dynamically filters out ghost/empty players (e.g. Brave when Stopped + CanPlay=false + stale artUrl)!
Singleton {
    id: root

    property int selectedIndex: 0
    property bool explicitlySelected: false
    property var cavaBars: [0, 0, 0, 0, 0, 0, 0, 0]
    property int _filterRev: 0

    // Reactively re-evaluate player filter whenever any player starts/stops/clears track!
    Instantiator {
        model: Mpris.players.values
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onPlaybackStateChanged(): void { root._filterRev += 1; }
            function onIsPlayingChanged(): void { root._filterRev += 1; }
            function onTrackTitleChanged(): void { root._filterRev += 1; }
            function onCanPlayChanged(): void { root._filterRev += 1; }
            function onCanPauseChanged(): void { root._filterRev += 1; }
            function onCanTogglePlayingChanged(): void { root._filterRev += 1; }
        }
    }

    function isValidPlayer(p: MprisPlayer): bool {
        if (!p)
            return false;
        if (p.isPlaying)
            return true;
        const hasTitle = !!(p.trackTitle && p.trackTitle.trim().length > 0);
        const canDoPlayback = !!(p.canPlay || p.canPause || p.canTogglePlaying);
        // Filter out stopped/empty browser ghost instances (Chromium/Brave keeps a stale artUrl even when empty!)
        if (!canDoPlayback && !hasTitle)
            return false;
        if (p.playbackState === MprisPlaybackState.Stopped && !hasTitle)
            return false;
        return hasTitle || (canDoPlayback && p.lengthSupported && p.length > 0);
    }

    readonly property var players: {
        void _filterRev;
        return Mpris.players.values.filter(p => isValidPlayer(p));
    }
    readonly property int playerCount: players.length
    readonly property bool hasMedia: playerCount > 0

    // Prefer an actively playing player; otherwise honor user-selected index or first valid player
    readonly property MprisPlayer activePlayer: {
        if (playerCount === 0)
            return null;
        if (explicitlySelected && selectedIndex >= 0 && selectedIndex < playerCount)
            return players[selectedIndex];
        if (selectedIndex >= 0 && selectedIndex < playerCount && players[selectedIndex]?.isPlaying)
            return players[selectedIndex];
        const playing = players.find(p => p && p.isPlaying);
        if (playing)
            return playing;
        return players[Math.max(0, Math.min(playerCount - 1, selectedIndex))] ?? players[0];
    }

    readonly property bool isPlaying: !!activePlayer?.isPlaying
    readonly property string trackTitle: activePlayer?.trackTitle || ""
    readonly property string trackArtist: activePlayer?.trackArtist || ""
    readonly property string trackAlbum: activePlayer?.trackAlbum || ""
    readonly property string trackArtUrl: activePlayer?.trackArtUrl || ""
    readonly property string playerIdentity: activePlayer?.identity || "Media"

    readonly property string bannerText: {
        if (trackTitle && trackArtist)
            return trackTitle + "  —  " + trackArtist;
        return trackTitle || playerIdentity;
    }

    readonly property bool visualizerEnabled: StateStore.visualizerEnabled
    // Only run Cava while media is actively playing AND visualizer is enabled AND bar is visible!
    readonly property bool cavaShouldRun: isPlaying && visualizerEnabled && ShellState.barsVisible && !ShellState.locked

    property string _lastTrackKey: ""
    property int _lastPlayerCount: 0
    property bool _wasPlaying: false
    property bool _settled: false

    Timer {
        interval: 1200
        running: true
        onTriggered: {
            root._lastTrackKey = root.trackTitle + "|" + root.trackArtist + "|" + root.trackArtUrl;
            root._lastPlayerCount = root.playerCount;
            root._wasPlaying = root.isPlaying;
            root._settled = true;
        }
    }

    onTrackTitleChanged: _checkPulse()
    onTrackArtUrlChanged: _checkPulse()
    onIsPlayingChanged: {
        if (_settled && isPlaying && !_wasPlaying && hasMedia)
            ShellState.triggerMediaPulse();
        _wasPlaying = isPlaying;
    }
    onPlayerCountChanged: {
        if (selectedIndex >= playerCount) {
            selectedIndex = Math.max(0, playerCount - 1);
            explicitlySelected = false;
        }
        if (_settled && playerCount > _lastPlayerCount)
            ShellState.triggerMediaPulse();
        _lastPlayerCount = playerCount;
    }

    function _checkPulse(): void {
        if (!_settled)
            return;
        const key = trackTitle + "|" + trackArtist + "|" + trackArtUrl;
        if (key !== _lastTrackKey && trackTitle !== "") {
            _lastTrackKey = key;
            ShellState.triggerMediaPulse();
        }
    }

    function selectPlayer(index: int): void {
        if (index >= 0 && index < playerCount) {
            selectedIndex = index;
            explicitlySelected = true;
        }
    }

    function togglePlaying(): void {
        if (activePlayer?.canTogglePlaying)
            activePlayer.togglePlaying();
    }

    function stopPlayer(): void {
        if (activePlayer?.canControl)
            activePlayer.stop();
    }

    function next(): void {
        if (activePlayer?.canGoNext)
            activePlayer.next();
    }

    function previous(): void {
        if (activePlayer?.canGoPrevious)
            activePlayer.previous();
    }

    function seekBy(deltaSec: real): void {
        if (!activePlayer?.canSeek)
            return;
        activePlayer.seek(deltaSec);
    }

    function toggleShuffle(): void {
        if (activePlayer?.shuffleSupported)
            activePlayer.shuffle = !activePlayer.shuffle;
    }

    function cycleLoopState(): void {
        if (!activePlayer?.loopSupported)
            return;
        const cur = activePlayer.loopState;
        if (cur === MprisLoopState.None)
            activePlayer.loopState = MprisLoopState.Playlist;
        else if (cur === MprisLoopState.Playlist)
            activePlayer.loopState = MprisLoopState.Track;
        else
            activePlayer.loopState = MprisLoopState.None;
    }

    function cycleRate(): void {
        if (!activePlayer)
            return;
        const minR = activePlayer.minRate || 1.0;
        const maxR = activePlayer.maxRate || 1.0;
        if (maxR <= minR + 0.01)
            return;
        const steps = [0.75, 1.0, 1.25, 1.5, 2.0].filter(r => r >= minR && r <= maxR);
        if (steps.length < 2)
            return;
        const cur = activePlayer.rate || 1.0;
        let nextIdx = steps.findIndex(r => r > cur + 0.05);
        if (nextIdx < 0)
            nextIdx = 0;
        activePlayer.rate = steps[nextIdx];
    }

    function raisePlayer(): void {
        if (activePlayer?.canRaise) {
            activePlayer.raise();
            ShellState.closeOverlay();
        }
    }

    function quitPlayer(): void {
        if (activePlayer?.canQuit)
            activePlayer.quit();
    }

    function formatTime(seconds: real): string {
        if (!seconds || seconds < 0 || !isFinite(seconds))
            return "0:00";
        const total = Math.floor(seconds);
        const mins = Math.floor(total / 60);
        const secs = total % 60;
        return mins + ":" + (secs < 10 ? "0" : "") + secs;
    }

    onCavaShouldRunChanged: {
        if (!cavaShouldRun)
            cavaBars = [0, 0, 0, 0, 0, 0, 0, 0];
    }

    // Ultra-lightweight on-demand Cava process (24fps, 8 bars, stops when paused or disabled!)
    Process {
        id: cavaProc
        running: root.cavaShouldRun
        command: ["cava", "-p", Qt.resolvedUrl("data/cava.conf").toString().replace(/^file:\/\//, "")]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(";");
                if (parts.length < 8)
                    return;
                const vals = [];
                for (let i = 0; i < 8; i++)
                    vals.push(Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)));
                root.cavaBars = vals;
            }
        }
    }
}
