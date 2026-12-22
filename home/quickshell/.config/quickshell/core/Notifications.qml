pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import ".."

// Native NotificationServer with persistent history across boots stored OUTSIDE
// ~/.config/quickshell (~/.local/state/quickshell/notifications.json).
// IMPORTANT: `history` and `activeToast` ONLY store pure JSON-safe primitives
// (never raw C++ Notification/NotificationAction QObjects!) to prevent Qt 6.12
// QVariantMap/QV4 crashes when ListView delegates instantiate.
Singleton {
    id: root

    property var history: []
    property var activeToast: null
    property int toastRevision: 0
    property bool toastPaused: false
    property int _nextUid: 1
    property bool _historyLoaded: false
    property var _pendingNative: []
    // Internal live C++ notification references (never bound to ListView/Repeater!)
    property var _liveNotifs: ({})

    readonly property bool dnd: StateStore.dnd
    readonly property int count: history.length
    readonly property int unreadCount: {
        let u = 0;
        for (let i = 0; i < history.length; i++) {
            if (!history[i].read)
                u += 1;
        }
        return u;
    }
    readonly property string historyPath: StateStore.stateDir + "/notifications.json"

    function cleanText(raw: string): string {
        if (!raw)
            return "";
        return raw.replace(/<[^>]*>/g, "")
            .replace(/&amp;/g, "&")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"")
            .trim();
    }

    function resolveIcon(appIcon: string, image: string, appName: string): string {
        if (image && image.length > 0)
            return image.startsWith("/") ? "file://" + image : image;
        if (appIcon && appIcon.length > 0) {
            if (appIcon.startsWith("/"))
                return "file://" + appIcon;
            if (appIcon.startsWith("file:") || appIcon.startsWith("image:"))
                return appIcon;
            const themed = Quickshell.iconPath(appIcon, true);
            if (themed)
                return themed;
        }
        if (appName) {
            const entry = DesktopEntries.heuristicLookup(appName);
            if (entry?.icon) {
                const entryIcon = Quickshell.iconPath(entry.icon, true);
                if (entryIcon)
                    return entryIcon;
            }
        }
        return "";
    }

    function relativeTime(timestampMs: real, nowDate: date): string {
        const diffSec = Math.max(0, Math.floor((nowDate.getTime() - timestampMs) / 1000));
        if (diffSec < 60)
            return "now";
        const mins = Math.floor(diffSec / 60);
        if (mins < 60)
            return mins + "m ago";
        const hours = Math.floor(mins / 60);
        if (hours < 24)
            return hours + "h ago";
        return Math.floor(hours / 24) + "d ago";
    }

    function _saveHistorySoon(): void {
        if (!_historyLoaded)
            return;
        saveTimer.restart();
    }

    function _saveHistoryNow(): void {
        const serializable = history.map(item => ({
            uid: item.uid,
            id: item.live ? item.id : (item.previousId ?? item.id),
            appName: item.appName,
            iconSource: item.iconSource && !item.iconSource.startsWith("image://qsimage") ? item.iconSource : "",
            summary: item.summary,
            body: item.body,
            urgency: item.urgency ?? 1,
            read: !!item.read,
            timestamp: item.timestamp
        }));
        StateStore.writeJson(historyPath, JSON.stringify({
            unreadCount: unreadCount,
            items: serializable
        }));
    }

    function _loadHistoryFromText(raw: string): void {
        if (_historyLoaded) return;
        if (raw && raw.trim() !== "") {
            try {
                const parsed = JSON.parse(raw);
                const items = Array.isArray(parsed.items) ? parsed.items : (Array.isArray(parsed) ? parsed : []);
                const legacyUnread = typeof parsed.unreadCount === "number" ? parsed.unreadCount : 0;
                let maxUid = root._nextUid;
                const loaded = items.map((item, idx) => {
                    const uid = Number(item.uid) || maxUid++;
                    if (uid >= maxUid)
                        maxUid = uid + 1;
                    const isRead = typeof item.read === "boolean" ? item.read : (idx >= legacyUnread);
                    return {
                        uid: uid,
                        id: -uid,
                        previousId: Number(item.id) || 0,
                        live: false,
                        appName: String(item.appName || "Notification"),
                        iconSource: String(item.iconSource || ""),
                        summary: String(item.summary || ""),
                        body: String(item.body || ""),
                        urgency: Number(item.urgency ?? 1),
                        resident: false,
                        read: isRead,
                        timestamp: Number(item.timestamp) || Date.now(),
                        actions: []
                    };
                });
                root._nextUid = maxUid;
                const existingIds = new Set(root.history.map(i => i.uid));
                root.history = root.history.concat(loaded.filter(i => !existingIds.has(i.uid)));
            } catch (e) {
                console.warn("Notifications: failed to load persisted history:", e);
            }
        }
        _historyLoaded = true;
        const pending = _pendingNative;
        _pendingNative = [];
        for (const notification of pending)
            receiveNotification(notification);
    }

    function receiveNotification(notification: var): void {
        if (!notification)
            return;
        const appName = String(notification.appName || "Notification");
        const summary = cleanText(notification.summary) || appName;
        const body = cleanText(notification.body);

        // Reattach native objects after hot reload without duplicating persisted entries
        const previous = history.find(item => notification.lastGeneration
            ? item.previousId === notification.id || item.id === notification.id ||
                (item.appName === appName && item.summary === summary && item.body === body)
            : item.live && item.id === notification.id);

        const uid = previous ? previous.uid : _nextUid++;

        // Store live C++ object ONLY in internal non-model map, never inside history items!
        _liveNotifs[uid] = notification;
        try {
            notification.closed.connect(() => {
                if (root._liveNotifs[uid] === notification)
                    delete root._liveNotifs[uid];
            });
        } catch (e) {}

        // Extract pure primitive action descriptors
        const rawActions = notification.actions ?? [];
        const safeActions = [];
        for (let i = 0; i < rawActions.length; i++) {
            const act = rawActions[i];
            if (act)
                safeActions.push({ idx: i, text: String(act.text || "Open") });
        }

        const isRead = notification.lastGeneration
            ? (previous ? !!previous.read : true)
            : (ShellState.mode === "notifications");

        const entry = {
            uid: uid,
            id: Number(notification.id) || 0,
            previousId: Number(notification.id) || 0,
            live: true,
            appName: appName,
            iconSource: String(resolveIcon(notification.appIcon, notification.image, appName) || ""),
            summary: summary,
            body: body,
            urgency: Number(notification.urgency ?? 1),
            resident: !!notification.resident,
            read: isRead,
            timestamp: previous?.timestamp || Date.now(),
            actions: safeActions
        };

        history = [entry].concat(history.filter(item => item.uid !== uid));
        if (notification.lastGeneration) {
            _saveHistorySoon();
            return;
        }
        _saveHistorySoon();

        if (!dnd && !ShellState.locked && !ShellState.modalOpen) {
            activeToast = entry;
            toastRevision += 1;
            toastTimer.interval = notification.expireTimeout > 0
                ? Math.max(2500, Math.min(12000, notification.expireTimeout))
                : Settings.notificationTimeoutMs;
            if (!toastPaused)
                toastTimer.restart();
            ShellState.showToast();
        }
    }

    // Push an internal shell notification (e.g. screenshot, recording, timer)
    function pushInternal(appName: string, summary: string, body: string, imagePath = "", timeoutMs = 4500): void {
        const uid = root._nextUid++;
        const entry = {
            uid: uid,
            id: -uid,
            previousId: -uid,
            live: false,
            appName: String(appName || "Quickshell"),
            iconSource: imagePath ? (imagePath.startsWith("/") ? "file://" + imagePath : String(imagePath)) : "",
            summary: String(summary || appName),
            body: String(body || ""),
            urgency: Number(NotificationUrgency.Normal),
            resident: false,
            read: ShellState.mode === "notifications",
            timestamp: Date.now(),
            actions: []
        };
        root.history = [entry].concat(root.history);
        root._saveHistorySoon();

        if (!root.dnd && !ShellState.locked && !ShellState.modalOpen) {
            root.activeToast = entry;
            root.toastRevision += 1;
            toastTimer.interval = Math.max(2000, timeoutMs);
            if (!root.toastPaused)
                toastTimer.restart();
            ShellState.showToast();
        }
    }

    function markRead(uid: int): void {
        let changed = false;
        const next = history.map(item => {
            if (item.uid === uid && !item.read) {
                changed = true;
                return Object.assign({}, item, { read: true });
            }
            return item;
        });
        if (changed) {
            history = next;
            _saveHistorySoon();
        }
    }

    // Clears the currently shown toast and leaves it in history.
    // Manual dismissal (right-click, X button, or IPC dismissToast/clearToast) marks it as read!
    function dismissToast(markAsRead = false): void {
        const currentUid = activeToast ? activeToast.uid : -1;
        toastTimer.stop();
        toastPaused = false;
        activeToast = null;
        if (markAsRead && currentUid >= 0)
            markRead(currentUid);
        ShellState.closeToast();
    }

    function dismiss(uid: int): void {
        const live = _liveNotifs[uid];
        if (live) {
            delete _liveNotifs[uid];
            try {
                live.dismiss();
            } catch (e) {}
        }
        history = history.filter(item => item.uid !== uid);
        if (activeToast && activeToast.uid === uid)
            dismissToast(false);
        _saveHistorySoon();
    }

    function clearAll(): void {
        for (const key in _liveNotifs) {
            const live = _liveNotifs[key];
            if (live) {
                try {
                    live.dismiss();
                } catch (e) {}
            }
        }
        _liveNotifs = ({});
        history = [];
        dismissToast(false);
        _saveHistorySoon();
    }

    function markAllRead(): void {
        if (unreadCount === 0)
            return;
        history = history.map(item => item.read ? item : Object.assign({}, item, { read: true }));
        _saveHistorySoon();
    }

    function toggleDnd(): void {
        setDnd(!StateStore.dnd);
    }

    function setDnd(enabled: bool): void {
        StateStore.dnd = enabled;
        StateStore.saveSoon();
        if (enabled)
            dismissToast(false);
    }

    function invokeAction(uid: int, actionIdx: int): void {
        const item = history.find(h => h.uid === uid);
        const live = _liveNotifs[uid];
        if (live) {
            try {
                const acts = live.actions ?? [];
                if (actionIdx >= 0 && actionIdx < acts.length && acts[actionIdx])
                    acts[actionIdx].invoke();
            } catch (e) {}
        }
        if (item && !item.resident)
            dismiss(uid);
        else
            dismissToast(true);
    }

    onToastPausedChanged: {
        if (!activeToast)
            return;
        if (toastPaused)
            toastTimer.stop();
        else
            toastTimer.restart();
    }

    Connections {
        target: ShellState
        function onModeChanged(): void {
            if (ShellState.mode === "notifications")
                root.markAllRead();
            if (ShellState.mode !== "toast" && root.activeToast !== null) {
                toastTimer.stop();
                root.toastPaused = false;
                root.activeToast = null;
            }
        }
    }

    Component.onDestruction: { if (_historyLoaded) _saveHistoryNow(); }

    FileView {
        id: historyFile
        path: StateStore.dirsReady ? root.historyPath : ""
        printErrors: false
        onLoaded: root._loadHistoryFromText(text())
        onLoadFailed: { if (StateStore.dirsReady) root._loadHistoryFromText(""); }
    }

    Timer {
        id: saveTimer
        interval: 350
        onTriggered: root._saveHistoryNow()
    }

    Timer {
        id: toastTimer
        interval: Settings.notificationTimeoutMs
        onTriggered: root.dismissToast(false)
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true;
            if (!root._historyLoaded)
                root._pendingNative = root._pendingNative.concat([notification]);
            else
                root.receiveNotification(notification);
        }
    }
}
