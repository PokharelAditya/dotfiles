pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import ".."

// Zero-polling native MPRIS media controller + playerctld MRU ordering +
// per-app PipeWire stream volume (like pavucontrol) + on-demand Cava visualizer.
Singleton {
    id: root

    property int selectedIndex: 0
    property bool explicitlySelected: false
    property var cavaBars: [0, 0, 0, 0, 0, 0, 0, 0]
    property int _filterRev: 0
    property int _audioStreamRev: 0
    property var _playerctldOrder: []
    property var _localActivityTs: ({})

    readonly property string orderScriptPath: Qt.resolvedUrl("../scripts/mpris-order.py").toString().replace(/^file:\/\//, "")

    function _touchActivity(dbusName: string): void {
        if (!dbusName || dbusName === "org.mpris.MediaPlayer2.playerctld")
            return;
        const next = Object.assign({}, _localActivityTs);
        next[dbusName] = Date.now();
        _localActivityTs = next;
    }

    // Reactively re-evaluate player filter & activity timestamps whenever any player updates
    Instantiator {
        model: Mpris.players.values
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onPlaybackStateChanged(): void {
                root._touchActivity(modelData.dbusName);
                root._filterRev += 1;
            }
            function onIsPlayingChanged(): void {
                if (modelData.isPlaying)
                    root._touchActivity(modelData.dbusName);
                root._filterRev += 1;
            }
            function onTrackTitleChanged(): void {
                root._touchActivity(modelData.dbusName);
                root._filterRev += 1;
            }
            function onCanPlayChanged(): void { root._filterRev += 1; }
            function onCanPauseChanged(): void { root._filterRev += 1; }
            function onCanTogglePlayingChanged(): void { root._filterRev += 1; }
        }
    }

    function isValidPlayer(p: MprisPlayer): bool {
        if (!p)
            return false;
        // CRITICAL: Filter out playerctld proxy bus name so it NEVER shows a duplicate player!
        const bus = String(p.dbusName || "");
        if (bus === "org.mpris.MediaPlayer2.playerctld" || bus.endsWith(".playerctld"))
            return false;
        if (p.isPlaying)
            return true;
        const hasTitle = !!(p.trackTitle && p.trackTitle.trim().length > 0);
        const canDoPlayback = !!(p.canPlay || p.canPause || p.canTogglePlaying);
        // Filter out stopped/empty browser ghost instances (Chromium/Brave keeps stale artUrl)
        if (!canDoPlayback && !hasTitle)
            return false;
        if (p.playbackState === MprisPlaybackState.Stopped && !hasTitle)
            return false;
        return hasTitle || (canDoPlayback && p.lengthSupported && p.length > 0);
    }

    // Filtered, deduplicated players sorted strictly MOST RECENT FIRST (synced with playerctld!)
    readonly property var players: {
        void _filterRev;
        const order = _playerctldOrder;
        const tsMap = _localActivityTs;
        const seen = ({});
        const valid = [];
        for (const p of Mpris.players.values) {
            if (!isValidPlayer(p))
                continue;
            const key = String(p.dbusName || p.uniqueId || p.identity || "");
            if (seen[key])
                continue;
            seen[key] = true;
            valid.push(p);
        }
        valid.sort((a, b) => {
            const busA = String(a.dbusName || "");
            const busB = String(b.dbusName || "");
            const idxA = order.indexOf(busA);
            const idxB = order.indexOf(busB);
            if (idxA !== -1 && idxB !== -1 && idxA !== idxB)
                return idxA - idxB;
            if (idxA !== -1 && idxB === -1)
                return -1;
            if (idxB !== -1 && idxA === -1)
                return 1;
            if (a.isPlaying !== b.isPlaying)
                return a.isPlaying ? -1 : 1;
            const tA = tsMap[busA] || 0;
            const tB = tsMap[busB] || 0;
            if (tA !== tB)
                return tB - tA;
            return String(a.identity || "").localeCompare(String(b.identity || ""));
        });
        return valid;
    }

    readonly property int playerCount: players.length
    readonly property bool hasMedia: playerCount > 0

    // Main bar ALWAYS displays the most recent player (players[0]), matching `playerctl --player=playerctld`!
    readonly property MprisPlayer barPlayer: playerCount > 0 ? players[0] : null

    // Panel active player: defaults to most recent (players[0]), switchable via click or Tab/Shift+Tab
    readonly property MprisPlayer activePlayer: {
        if (playerCount === 0)
            return null;
        if (explicitlySelected && selectedIndex >= 0 && selectedIndex < playerCount)
            return players[selectedIndex];
        return players[0];
    }

    // Bar-facing properties (always mirror most recent / playerctld!)
    readonly property bool isPlaying: !!barPlayer?.isPlaying
    readonly property string trackTitle: barPlayer?.trackTitle || ""
    readonly property string trackArtist: barPlayer?.trackArtist || ""
    readonly property string trackAlbum: barPlayer?.trackAlbum || ""
    readonly property string trackArtUrl: barPlayer?.trackArtUrl || ""
    readonly property string playerIdentity: barPlayer?.identity || "Media"

    // Panel-facing properties (follow activePlayer!)
    readonly property bool panelIsPlaying: !!activePlayer?.isPlaying
    readonly property string panelTrackTitle: activePlayer?.trackTitle || ""
    readonly property string panelTrackArtist: activePlayer?.trackArtist || ""
    readonly property string panelTrackAlbum: activePlayer?.trackAlbum || ""
    readonly property string panelTrackArtUrl: activePlayer?.trackArtUrl || ""
    readonly property string panelPlayerIdentity: activePlayer?.identity || "Media"

    readonly property string bannerText: {
        if (trackTitle && trackArtist)
            return trackTitle + "  —  " + trackArtist;
        return trackTitle || playerIdentity;
    }

    // === PER-APP PIPEWIRE STREAM VOLUME (same as pavucontrol!) ===
    // Track ALL PipeWire stream audio nodes (both isSink true/false; filter to Stream/Output/Audio after ready!)
    readonly property var audioStreamNodes: {
        if (!hasMedia || !ShellState.barsVisible || ShellState.locked || ProfileService.sleeping)
            return [];
        const list = [];
        for (const n of Pipewire.nodes.values) {
            if (!n || !n.isStream || !n.audio)
                continue;
            const nm = String(n.name || "").toLowerCase();
            if (nm === "cava" || nm.includes("audiorelay"))
                continue;
            list.push(n);
        }
        return list;
    }

    PwObjectTracker {
        objects: root.audioStreamNodes
    }

    Instantiator {
        model: root.audioStreamNodes
        delegate: Connections {
            required property PwNode modelData
            target: modelData
            function onReadyChanged(): void { root._audioStreamRev += 1; }
            function onPropertiesChanged(): void { root._audioStreamRev += 1; }
        }
    }

    Instantiator {
        model: root.audioStreamNodes
        delegate: Connections {
            required property PwNode modelData
            target: modelData?.audio ?? null
            function onVolumesChanged(): void { root._audioStreamRev += 1; }
            function onMutedChanged(): void { root._audioStreamRev += 1; }
        }
    }

    function _normToken(s: string): string {
        return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    function _streamNodesForPlayer(player: MprisPlayer): var {
        void _audioStreamRev;
        if (!player)
            return [];
        const bus = String(player.dbusName || "");
        const busSuffix = bus.replace(/^org\.mpris\.MediaPlayer2\./i, "");
        const busAppPart = busSuffix.split(".")[0] || "";
        const pidMatch = bus.match(/instance(\d+)/i);
        const busPid = pidMatch ? pidMatch[1] : "";

        const pTokens = [];
        for (const raw of [player.desktopEntry, player.identity, busAppPart]) {
            const nt = _normToken(raw);
            if (nt.length >= 2 && !pTokens.includes(nt))
                pTokens.push(nt);
            // Also split desktop entries like "brave-browser" -> "brave"
            const firstWord = _normToken(String(raw || "").split(/[-.\s]/)[0]);
            if (firstWord.length >= 3 && !pTokens.includes(firstWord))
                pTokens.push(firstWord);
        }

        const pidHits = [];
        const nameHits = [];

        for (const n of audioStreamNodes) {
            if (!n || !n.ready || !n.audio)
                continue;
            const props = n.properties ?? ({});
            const mclass = String(props["media.class"] || "");
            if (mclass && mclass !== "Stream/Output/Audio")
                continue;

            const nPid = String(props["application.process.id"] || "");
            if (busPid && nPid && busPid === nPid) {
                pidHits.push(n);
                continue;
            }

            const nFields = [
                props["application.name"] || "",
                props["application.icon-name"] || "",
                props["application.process.binary"] || "",
                n.name || "",
                n.description || "",
                n.nickname || ""
            ];
            const joinedNorm = nFields.map(f => _normToken(f)).join(" ");
            const binNorm = _normToken(props["application.process.binary"] || "");

            let matched = false;
            for (const tok of pTokens) {
                if (joinedNorm.includes(tok)) {
                    matched = true;
                    break;
                }
                // Match "chromium"/"chrome" <-> "brave" if binary is brave/chromium
                if (binNorm.length >= 3 && tok.includes(binNorm)) {
                    matched = true;
                    break;
                }
            }
            if (matched)
                nameHits.push(n);
        }

        return pidHits.length > 0 ? pidHits : nameHits;
    }

    readonly property var activeAppNodes: _streamNodesForPlayer(activePlayer)
    readonly property bool hasAppVolume: activeAppNodes.length > 0
    readonly property int appVolume: {
        void _audioStreamRev;
        if (activeAppNodes.length === 0)
            return 100;
        return Math.max(0, Math.min(100, Math.round(activeAppNodes[0].audio.volume * 100)));
    }
    readonly property bool appMuted: {
        void _audioStreamRev;
        if (activeAppNodes.length === 0)
            return false;
        return !!activeAppNodes[0].audio.muted;
    }

    function _setNodesVolume(nodes: var, pct: real): void {
        if (!nodes || nodes.length === 0)
            return;
        const clamped = Math.max(0, Math.min(100, pct));
        for (const n of nodes) {
            if (n?.ready && n.audio) {
                n.audio.volume = clamped / 100.0;
                if (n.audio.muted && clamped > 0)
                    n.audio.muted = false;
            }
        }
        _audioStreamRev += 1;
    }

    function setActiveAppVolumePercent(pct: real): void {
        _setNodesVolume(activeAppNodes, pct);
    }

    function adjustActiveAppVolumeBy(deltaPct: int): void {
        if (deltaPct === 0 || activeAppNodes.length === 0)
            return;
        const cur = Math.round(activeAppNodes[0].audio.volume * 100);
        _setNodesVolume(activeAppNodes, cur + deltaPct);
    }

    function toggleActiveAppMute(): void {
        if (activeAppNodes.length === 0)
            return;
        const nextMute = !activeAppNodes[0].audio.muted;
        for (const n of activeAppNodes) {
            if (n?.ready && n.audio)
                n.audio.muted = nextMute;
        }
        _audioStreamRev += 1;
    }

    function adjustBarAppVolumeBy(deltaPct: int): void {
        if (deltaPct === 0)
            return;
        const nodes = _streamNodesForPlayer(barPlayer);
        if (nodes.length === 0)
            return;
        const cur = Math.round(nodes[0].audio.volume * 100);
        _setNodesVolume(nodes, cur + deltaPct);
    }

    readonly property bool visualizerEnabled: StateStore.visualizerEnabled
    property bool visualizerVisible: false
    readonly property bool cavaShouldRun: isPlaying && visualizerEnabled && visualizerVisible
        && ShellState.barsVisible && !ShellState.locked && !ProfileService.sleeping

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

    // Reset panel selection to most-recent (index 0) whenever MediaPanel opens or closes
    Connections {
        target: ShellState
        function onModeChanged(): void {
            if (ShellState.mode === "media" || ShellState.mode === "bar") {
                root.selectedIndex = 0;
                root.explicitlySelected = false;
            }
        }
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

    function selectNextPlayer(): void {
        if (playerCount <= 1)
            return;
        const cur = players.indexOf(activePlayer);
        selectedIndex = ((cur >= 0 ? cur : 0) + 1) % playerCount;
        explicitlySelected = true;
    }

    function selectPrevPlayer(): void {
        if (playerCount <= 1)
            return;
        const cur = players.indexOf(activePlayer);
        selectedIndex = ((cur >= 0 ? cur : 0) - 1 + playerCount) % playerCount;
        explicitlySelected = true;
    }

    // Bar controls act on barPlayer (most recent / playerctld); panel controls act on activePlayer!
    function toggleBarPlaying(): void {
        if (barPlayer?.canTogglePlaying)
            barPlayer.togglePlaying();
    }

    function barNext(): void {
        if (barPlayer?.canGoNext)
            barPlayer.next();
    }

    function barPrevious(): void {
        if (barPlayer?.canGoPrevious)
            barPlayer.previous();
    }

    // Configurable bar media actions (see conf/keybinds.json -> "bar.media")
    function runBarAction(action: string): bool {
        if (action === "openMedia") {
            ShellState.openMedia();
            return true;
        }
        if (action === "togglePlayPause") {
            toggleBarPlaying();
            return true;
        }
        if (action === "nextTrack") {
            barNext();
            return true;
        }
        if (action === "prevTrack") {
            barPrevious();
            return true;
        }
        if (action === "stop") {
            if (barPlayer?.canControl)
                barPlayer.stop();
            return true;
        }
        if (action === "toggleVisualizer") {
            StateStore.toggleVisualizer();
            return true;
        }
        if (action === "mute") {
            Desktop.toggleMute(false);
            return true;
        }
        return false;
    }

    function _applyMediaVolumeAction(action: string, event: var, state: var): bool {
        if (action !== "appVolumeUp" && action !== "appVolumeDown")
            return false;
        const vol = Keybinds.scroll.volume;
        state.volAcc = state.volAcc || ({ acc: 0 });
        const delta = Desktop.consumeLevelWheel(event, state.volAcc, vol.mouseStep, vol.touchpadStep, vol.touchpadThreshold);
        if (delta !== 0)
            adjustBarAppVolumeBy((action === "appVolumeUp" ? 1 : -1) * Math.abs(delta));
        return true;
    }

    // Shared configurable wheel/swipe handler for the bar media pill + media focus pill.
    function handleBarWheel(event: var, state: var): void {
        if (!event || !state)
            return;
        const mcfg = Keybinds.scroll.media;
        const isTp = Desktop.isTouchpadWheel(event);
        const shiftHeld = !!(event.modifiers & Qt.ShiftModifier);
        const px = event.pixelDelta?.x ?? 0;
        const py = event.pixelDelta?.y ?? 0;
        const ax = event.angleDelta?.x ?? 0;
        const ay = event.angleDelta?.y ?? 0;
        const usePx = (px !== 0 || py !== 0);
        const horizontal = usePx ? (Math.abs(px) >= Math.abs(py)) : (Math.abs(ax) >= Math.abs(ay));
        const now = Date.now();

        if (shiftHeld || horizontal) {
            let gesture = "wheelRight";
            if (isTp) {
                if (horizontal) {
                    const dir = ax !== 0 ? ax : px;
                    gesture = dir > 0 ? "wheelRight" : "wheelLeft";
                } else {
                    const dir = ay !== 0 ? ay : py;
                    gesture = dir < 0 ? "shiftWheelUp" : "shiftWheelDown";
                }
            } else {
                const raw = horizontal ? (ax !== 0 ? ax : px) : ay;
                if (shiftHeld)
                    gesture = raw > 0 ? "shiftWheelUp" : "shiftWheelDown";
                else
                    gesture = raw > 0 ? "wheelRight" : "wheelLeft";
            }
            const action = Keybinds.barAction("media", gesture);
            if (_applyMediaVolumeAction(action, event, state))
                return;
            if (action === "none")
                return;
            if (now - (state.lastTrackWheelMs || 0) >= mcfg.mouseCooldownMs) {
                if (runBarAction(action))
                    state.lastTrackWheelMs = now;
            }
            return;
        }

        if (!isTp) {
            const gesture = ay > 0 ? "wheelUp" : "wheelDown";
            const action = Keybinds.barAction("media", gesture);
            if (_applyMediaVolumeAction(action, event, state))
                return;
            if (action === "none")
                return;
            if (now - (state.lastTrackWheelMs || 0) < mcfg.mouseCooldownMs)
                return;
            if (runBarAction(action))
                state.lastTrackWheelMs = now;
        } else {
            const dy = py !== 0 ? py : (ay / mcfg.touchpadAngleScale);
            state.tpTrackAcc = (state.tpTrackAcc || 0) + dy;
            if (Math.abs(state.tpTrackAcc) < mcfg.touchpadThreshold)
                return;
            const dir = state.tpTrackAcc > 0 ? 1 : -1;
            state.tpTrackAcc = 0;
            const gesture = dir > 0 ? "wheelUp" : "wheelDown";
            const action = Keybinds.barAction("media", gesture);
            if (_applyMediaVolumeAction(action, event, state))
                return;
            if (action === "none")
                return;
            if (now - (state.lastTrackWheelMs || 0) >= mcfg.touchpadCooldownMs) {
                if (runBarAction(action))
                    state.lastTrackWheelMs = now;
            }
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

    // Single zero-polling playerctld MRU order watcher
    property bool _cleanedOrderProc: false
    Process {
        id: cleanupOrderProc
        command: ["sh", "-c", "pkill -f 'scripts/mpris-order\\.py' 2>/dev/null || true"]
        running: true
        onExited: root._cleanedOrderProc = true
    }

    Process {
        id: mprisOrderProc
        command: ["python3", root.orderScriptPath]
        running: root._cleanedOrderProc
        stdout: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (!line)
                    return;
                try {
                    const d = JSON.parse(line);
                    if (Array.isArray(d.order)) {
                        root._playerctldOrder = d.order;
                        if (ShellState.mode !== "media") {
                            root.selectedIndex = 0;
                            root.explicitlySelected = false;
                        }
                    }
                } catch (e) {}
            }
        }
        onExited: orderRestartTimer.restart()
    }

    Timer {
        id: orderRestartTimer
        interval: 5000
        onTriggered: {
            if (!mprisOrderProc.running)
                mprisOrderProc.running = true;
        }
    }

    // Ultra-lightweight on-demand Cava process (24fps, 8 bars, stops when paused or disabled!)
    Process {
        id: cavaProc
        running: root.cavaShouldRun
        command: ["cava", "-p", Qt.resolvedUrl("../data/cava.conf").toString().replace(/^file:\/\//, "")]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(";");
                if (parts.length < 8)
                    return;
                const vals = [];
                for (let i = 0; i < 8; i++)
                    vals.push(Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)));
                if (root.cavaShouldRun && vals.some((v, i) => v !== root.cavaBars[i]))
                    root.cavaBars = vals;
            }
        }
    }
}
