pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var history: []
    property var activeToast: null
    property int unreadCount: 0
    property bool dnd: false
    property bool toastPaused: false
    property int _nextUid: 1

    readonly property int count: history.length

    function cleanText(raw: string): string {
        if (!raw)
            return "";
        return raw.replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").trim();
    }

    function resolveIcon(appIcon: string, image: string, appName: string): string {
        if (image && image.length > 0)
            return image;
        if (appIcon && appIcon.length > 0) {
            if (appIcon.startsWith("/") || appIcon.startsWith("file:") || appIcon.startsWith("image:"))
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

    function dismissToast(): void {
        toastTimer.stop();
        activeToast = null;
        ShellState.closeToast();
    }

    function dismiss(uid: int): void {
        const target = history.find(item => item.uid === uid);
        if (target?.notif) {
            try {
                target.notif.dismiss();
            } catch (e) {}
        }
        history = history.filter(item => item.uid !== uid);
        if (activeToast && activeToast.uid === uid)
            dismissToast();
        if (unreadCount > history.length)
            unreadCount = history.length;
    }

    function clearAll(): void {
        for (const item of history) {
            if (item.notif) {
                try {
                    item.notif.dismiss();
                } catch (e) {}
            }
        }
        history = [];
        unreadCount = 0;
        dismissToast();
    }

    function markAllRead(): void {
        unreadCount = 0;
    }

    function toggleDnd(): void {
        dnd = !dnd;
        if (dnd)
            dismissToast();
    }

    function invokeAction(item: var, action: var): void {
        if (!action)
            return;
        try {
            action.invoke();
        } catch (e) {}
        if (item && !item.resident)
            dismiss(item.uid);
        else
            dismissToast();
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
                root.activeToast = null;
            }
        }
    }

    Timer {
        id: toastTimer
        interval: Settings.notificationTimeoutMs
        onTriggered: root.dismissToast()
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
            const uid = root._nextUid++;
            const entry = {
                uid: uid,
                id: notification.id,
                appName: notification.appName || "Notification",
                iconSource: root.resolveIcon(notification.appIcon, notification.image, notification.appName),
                summary: root.cleanText(notification.summary) || (notification.appName || "Notification"),
                body: root.cleanText(notification.body),
                urgency: notification.urgency,
                resident: notification.resident,
                timestamp: Date.now(),
                actions: notification.actions ?? [],
                notif: notification
            };

            const next = [entry].concat(root.history.filter(i => i.id !== notification.id));
            root.history = next.slice(0, 50);

            if (!notification.lastGeneration) {
                if (ShellState.mode !== "notifications")
                    root.unreadCount += 1;

                if (!root.dnd && !ShellState.locked && !ShellState.modalOpen) {
                    root.activeToast = entry;
                    const timeout = notification.expireTimeout > 0
                        ? Math.max(2500, Math.min(12000, notification.expireTimeout))
                        : Settings.notificationTimeoutMs;
                    toastTimer.interval = timeout;
                    if (!root.toastPaused)
                        toastTimer.restart();
                    ShellState.showToast();
                }
            }
        }
    }
}
