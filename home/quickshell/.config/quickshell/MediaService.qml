pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Zero-polling native MPRIS media controller + battery-friendly on-demand Cava visualizer.
Singleton {
    id: root

    property int selectedIndex: 0
    property bool explicitlySelected: false
    property var cavaBars: [0, 0, 0, 0, 0, 0, 0, 0]

    readonly property var players: Mpris.players.values
    readonly property int playerCount: players.length
    readonly property bool hasMedia: playerCount > 0

    // Prefer an actively playing player; otherwise honor user-selected index or first player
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
    readonly property string trackTitle: activePlayer?.trackTitle || activePlayer?.identity || ""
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
    property bool _settled: false

    Timer {
        interval: 1200
        running: true
        onTriggered: {
            root._lastTrackKey = root.trackTitle + "|" + root.trackArtist + "|" + root.trackArtUrl;
            root._lastPlayerCount = root.playerCount;
            root._settled = true;
        }
    }

    onTrackTitleChanged: _checkPulse()
    onTrackArtUrlChanged: _checkPulse()
    onPlayerCountChanged: {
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

    function next(): void {
        if (activePlayer?.canGoNext)
            activePlayer.next();
    }

    function previous(): void {
        if (activePlayer?.canGoPrevious)
            activePlayer.previous();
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

    // Ultra-lightweight on-demand Cava process (30fps, 8 bars, stops when paused or disabled!)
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
