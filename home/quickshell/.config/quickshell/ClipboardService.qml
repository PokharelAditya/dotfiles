pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var textItems: []
    property var imageItems: []
    property var emojis: []
    property bool loading: false
    property string _pendingEmoji: ""
    readonly property string script: Qt.resolvedUrl("scripts/clipboard.py").toString().replace(/^file:\/\//, "")
    Process {
        command: ["wl-paste", "--type", "text", "--watch", "python3", root.script, "store"]
        running: StateStore.loaded
    }
    Process {
        command: ["wl-paste", "--type", "image", "--watch", "python3", root.script, "store"]
        running: StateStore.loaded
    }
    function refresh(): void {
        if (listProc.running) return;
        loading = true;
        listProc.exec(["python3", script, "list"]);
    }
    function copyEntry(cid: string, isImage: bool): void {
        if (copyProc.running || !cid) return;
        copyProc.exec(["python3", script, "copy", cid]);
        ShellState.closeOverlay();
    }
    function deleteEntry(cid: string, unused = ""): void {
        if (!deleteProc.running && cid)
            deleteProc.exec(["python3", script, "delete", cid]);
    }
    function clearAll(): void {
        if (!deleteProc.running)
            deleteProc.exec(["python3", script, "wipe"]);
    }
    function typeEmoji(emoji: string, closeFirst: bool): void {
        if (!emoji || typeProc.running) return;
        StateStore.addRecentEmoji(emoji);
        _pendingEmoji = emoji;
        if (closeFirst) ShellState.closeOverlay();
        typeDelay.restart();
    }
    Timer {
        id: typeDelay
        interval: 90
        onTriggered: typeProc.exec(["wtype", "--", root._pendingEmoji])
    }
    FileView {
        path: Qt.resolvedUrl("data/emojis.json").toString().replace(/^file:\/\//, "")
        onLoaded: { try { root.emojis = JSON.parse(text()); } catch (e) {} }
    }
    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(text);
                    root.textItems = data.texts || [];
                    root.imageItems = data.images || [];
                } catch (e) {}
            }
        }
        onExited: root.loading = false
    }
    Process { id: copyProc }
    Process { id: deleteProc; onExited: root.refresh() }
    Process {
        id: typeProc
        onExited: (code, status) => {
            if (code !== 0)
                Notifications.pushInternal("Emojis", "Could not type emoji", "wtype needs the compositor's virtual keyboard protocol.");
        }
    }
}
