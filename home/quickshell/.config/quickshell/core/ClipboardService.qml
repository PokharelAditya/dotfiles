pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Singleton {
    id: root
    property var textItems: []
    property var imageItems: []
    property var emojis: []
    property bool loading: false
    property bool watchersReady: false
    readonly property bool historyVisible: ShellState.mode === "clipboard" && ShellState.clipboardTab !== "emojis"
    property bool _refreshQueued: false
    property string _pendingEmoji: ""
    property var _emojiQueue: []
    readonly property string script: Qt.resolvedUrl("../scripts/clipboard.py").toString().replace(/^file:\/\//, "")

    onHistoryVisibleChanged: {
        if (historyVisible) {
            refresh();
        } else {
            _refreshQueued = false;
            textItems = [];
            imageItems = [];
        }
    }

    // Clean any orphaned wl-paste watchers from prior crashes before launching strictly 2 fresh ones
    Process {
        id: cleanupWatchers
        command: ["sh", "-c", "pkill -f 'wl-paste.*clipboard\\.py store' 2>/dev/null || true"]
        running: StateStore.loaded
        onExited: root.watchersReady = true
    }

    Process {
        command: ["wl-paste", "--type", "text", "--watch", "python3", root.script, "store"]
        running: root.watchersReady
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "stored" && ShellState.mode === "clipboard")
                    root.refresh();
            }
        }
    }

    Process {
        command: ["wl-paste", "--type", "image", "--watch", "python3", root.script, "store"]
        running: root.watchersReady
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "stored" && ShellState.mode === "clipboard")
                    root.refresh();
            }
        }
    }

    function refresh(): void {
        if (!historyVisible)
            return;
        if (listProc.running) {
            _refreshQueued = true;
            return;
        }
        loading = true;
        listProc.exec(["python3", script, "list"]);
    }

    function copyEntry(cid: string, isImage: bool): void {
        if (!cid)
            return;
        ShellState.closeOverlay();
        Quickshell.execDetached(["python3", script, "copy", cid]);
    }

    function deleteEntry(cid: string, unused = ""): void {
        if (!deleteProc.running && cid)
            deleteProc.exec(["python3", script, "delete", cid]);
    }

    function clearAll(): void {
        if (!deleteProc.running)
            deleteProc.exec(["python3", script, "wipe"]);
    }

    // wtype's text mode silently drops non-ASCII keysyms; emoji must be sent as
    // XKB Unicode keysyms (-k U1F600 ...) one per Unicode codepoint.
    function emojiWtypeArgs(emoji: string): var {
        const args = ["wtype"];
        let i = 0;
        while (i < emoji.length) {
            const cp = emoji.codePointAt(i);
            args.push("-k", "U" + cp.toString(16).toUpperCase());
            i += cp > 0xFFFF ? 2 : 1;
        }
        return args;
    }

    function typeEmoji(emoji: string, closeFirst: bool): void {
        if (!emoji)
            return;
        StateStore.addRecentEmoji(emoji);
        _emojiQueue = _emojiQueue.concat([emoji]);
        if (closeFirst)
            ShellState.closeOverlay();
        if (!typeProc.running && !typeDelay.running) {
            typeDelay.interval = closeFirst ? 150 : 90;
            typeDelay.restart();
        }
    }

    function _pumpEmojiQueue(): void {
        if (typeProc.running || _emojiQueue.length === 0)
            return;
        const next = _emojiQueue[0];
        _emojiQueue = _emojiQueue.slice(1);
        _pendingEmoji = next;
        typeProc.exec(emojiWtypeArgs(next));
    }

    Timer {
        id: typeDelay
        interval: 90
        onTriggered: root._pumpEmojiQueue()
    }

    FileView {
        path: Qt.resolvedUrl("../data/emojis.json").toString().replace(/^file:\/\//, "")
        onLoaded: {
            try {
                root.emojis = JSON.parse(text());
            } catch (e) {}
        }
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                if (!root.historyVisible)
                    return;
                try {
                    const data = JSON.parse(text);
                    root.textItems = data.texts || [];
                    root.imageItems = data.images || [];
                } catch (e) {}
            }
        }
        onExited: {
            root.loading = false;
            if (root._refreshQueued) {
                root._refreshQueued = false;
                root.refresh();
            }
        }
    }

    Process { id: deleteProc; onExited: root.refresh() }

    Process {
        id: typeProc
        onExited: (code, status) => {
            if (code !== 0)
                Notifications.pushInternal("Emojis", "Could not type emoji", "wtype needs the compositor's virtual keyboard protocol.");
            if (root._emojiQueue.length > 0) {
                typeDelay.interval = 35;
                typeDelay.restart();
            }
        }
    }
}
