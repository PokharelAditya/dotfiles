pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// User-configurable panel keys, bar mouse/wheel actions, and scroll/swipe tuning.
// Loaded from ~/.config/quickshell/conf/keybinds.json (JSONC comments allowed).
// Missing keys fall back to the defaults below; changes reload live.
Singleton {
    id: root

    readonly property var defaultConfig: ({
        "panels": {
            "global": { "close": ["Escape", "q"] },
            "media": {
                "close": ["Escape", "q"],
                "nextPlayer": "Tab",
                "prevPlayer": "Shift+Tab",
                "volumeUp": "Up",
                "volumeDown": "Down",
                "playPause": "Space",
                "nextTrack": "j",
                "prevTrack": "k",
                "shuffle": "s",
                "repeat": "r",
                "stop": "e",
                "seekBack": "h",
                "seekForward": "l"
            },
            "calendar": {
                "close": ["Escape", "q"],
                "prevMonth": ["Left", "h"],
                "nextMonth": ["Right", "l"],
                "today": "t"
            },
            "weather": {
                "close": ["Escape", "q"],
                "prevHour": ["Left", "h"],
                "nextHour": ["Right", "l"],
                "commitCity": ["Return", "Enter"],
                "cancelCity": "Escape"
            },
            "power": {
                "close": ["Escape", "q"],
                "lock": "l",
                "exit": "e",
                "hibernate": "h",
                "reboot": "r",
                "shutdown": "s"
            },
            "launcher": {
                "close": ["Escape", "Ctrl+Q"],
                "up": ["Up", "Ctrl+K"],
                "down": ["Down", "Ctrl+J"],
                "nextTab": "Tab",
                "prevTab": "Shift+Tab",
                "leftTab": "Ctrl+H",
                "rightTab": "Ctrl+L",
                "activate": ["Return", "Enter", "Ctrl+O"],
                "closeWindow": "Ctrl+Shift+Q",
                "sortRecent": "Ctrl+R",
                "sortAlpha": "Ctrl+A",
                "sortFrequent": "Ctrl+M"
            },
            "tray": {
                "close": ["Escape", "q"],
                "back": ["Left", "Backspace"],
                "up": "Up",
                "down": "Down",
                "activate": ["Return", "Enter"],
                "submenu": "Right"
            },
            "calculator": {
                "close": ["Escape", "q"],
                "commit": ["Return", "Enter"]
            },
            "clipboard": {
                "close": ["Escape", "q"],
                "clearSearch": "Escape"
            },
            "notifications": {
                "close": ["Escape", "q"],
                "scrollDown": "j",
                "scrollUp": "k",
                "toggleDnd": "d",
                "clearAll": "c"
            },
            "capture": { "close": ["Escape", "q"] },
            "controls": { "close": ["Escape", "q"] },
            "performance": { "close": ["Escape", "q"], "cycleProfile": "p" },
            "timer": { "close": ["Escape", "q"] },
            "lock": {
                "submit": ["Return", "Enter"],
                "clear": "Escape"
            }
        },
        "bar": {
            "weather": { "left": "openWeather", "right": "none", "middle": "none" },
            "clock": { "left": "openCalendar", "right": "openTimer", "middle": "none" },
            "media": {
                "left": "openMedia",
                "right": "togglePlayPause",
                "middle": "togglePlayPause",
                "wheelUp": "prevTrack",
                "wheelDown": "nextTrack",
                "wheelLeft": "appVolumeDown",
                "wheelRight": "appVolumeUp",
                "shiftWheelUp": "appVolumeUp",
                "shiftWheelDown": "appVolumeDown"
            },
            "workspaces": {
                "left": "activateWorkspace",
                "right": "none",
                "middle": "none",
                "wheelUp": "prevWorkspace",
                "wheelDown": "nextWorkspace"
            },
            "sound": {
                "left": "audioMixer",
                "right": "toggleMute",
                "middle": "toggleMute",
                "wheelUp": "volumeUp",
                "wheelDown": "volumeDown",
                "wheelLeft": "volumeDown",
                "wheelRight": "volumeUp"
            },
            "mic": { "left": "toggleMicMute", "right": "toggleMicMute", "middle": "toggleMicMute" },
            "profile": { "left": "openRogControl", "right": "cycleProfile", "middle": "none" },
            "battery": { "left": "openControls", "right": "openPower", "middle": "none" },
            "notifications": { "left": "openNotifications", "right": "toggleDnd", "middle": "none" },
            "tray": {
                "left": "activate",
                "right": "openMenu",
                "middle": "secondaryActivate",
                "wheelUp": "scrollUp",
                "wheelDown": "scrollDown"
            },
            "recording": { "left": "stopRecording", "right": "none", "middle": "none" },
            "perf": { "left": "openPerformance", "right": "none", "middle": "none" },
            "toast": { "left": "openNotifications", "right": "dismissToast", "middle": "none" }
        },
        "scroll": {
            "volume": { "mouseStep": 5, "touchpadStep": 1, "touchpadThreshold": 3 },
            "brightness": { "mouseStep": 10, "touchpadStep": 1, "touchpadThreshold": 3 },
            "keyboardBacklight": { "mouseStep": 1, "touchpadStep": 1, "touchpadThreshold": 5 },
            "media": {
                "seekStepSec": 10,
                "mouseCooldownMs": 180,
                "touchpadThreshold": 20,
                "touchpadCooldownMs": 260,
                "touchpadAngleScale": 3.0
            },
            "calendar": {
                "mouseCooldownMs": 110,
                "touchpadThreshold": 24,
                "touchpadCooldownMs": 200,
                "touchpadAngleScale": 3.0
            },
            "weather": {
                "keyStepPx": 120,
                "touchpadMultiplier": 4.0,
                "touchpadAngleScale": 3.0
            },
            "workspaces": { "cooldownMs": 110 },
            "launcher": {
                "mouseStepPx": 72,
                "touchpadThreshold": 22,
                "touchpadCooldownMs": 180,
                "touchpadAngleScale": 3.0
            },
            "notifications": { "mouseStepPx": 84, "keyStepPx": 84 },
            "panelTouchpadBoost": 4.0
        }
    })

    property var _user: ({})
    readonly property var _config: root._merge(root.defaultConfig, root._user)
    readonly property var panels: _config.panels
    readonly property var bar: _config.bar
    readonly property var scroll: _config.scroll

    property var _comboCache: ({})
    readonly property int _modMask: Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier
    readonly property var _keyMap: ({
        "escape": Qt.Key_Escape, "esc": Qt.Key_Escape,
        "tab": Qt.Key_Tab, "backtab": Qt.Key_Backtab,
        "backspace": Qt.Key_Backspace, "return": Qt.Key_Return, "enter": Qt.Key_Enter,
        "space": Qt.Key_Space, "spacebar": Qt.Key_Space,
        "left": Qt.Key_Left, "right": Qt.Key_Right, "up": Qt.Key_Up, "down": Qt.Key_Down,
        "delete": Qt.Key_Delete, "del": Qt.Key_Delete, "insert": Qt.Key_Insert,
        "home": Qt.Key_Home, "end": Qt.Key_End, "pageup": Qt.Key_PageUp, "pagedown": Qt.Key_PageDown,
        "f1": Qt.Key_F1, "f2": Qt.Key_F2, "f3": Qt.Key_F3, "f4": Qt.Key_F4,
        "f5": Qt.Key_F5, "f6": Qt.Key_F6, "f7": Qt.Key_F7, "f8": Qt.Key_F8,
        "f9": Qt.Key_F9, "f10": Qt.Key_F10, "f11": Qt.Key_F11, "f12": Qt.Key_F12,
        "minus": Qt.Key_Minus, "plus": Qt.Key_Plus, "equal": Qt.Key_Equal,
        "comma": Qt.Key_Comma, "period": Qt.Key_Period, "slash": Qt.Key_Slash,
        "semicolon": Qt.Key_Semicolon, "apostrophe": Qt.Key_Apostrophe,
        "backslash": Qt.Key_Backslash, "bracketleft": Qt.Key_BracketLeft,
        "bracketright": Qt.Key_BracketRight, "grave": Qt.Key_QuoteLeft
    })

    FileView {
        id: keybindsFile
        path: Qt.resolvedUrl("../conf/keybinds.json").toString().replace(/^file:\/\//, "")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._parse(text())
    }

    function _merge(base, override): var {
        if (override === undefined)
            return base;
        if (override === null)
            return null;
        if (Array.isArray(base) || Array.isArray(override))
            return override;
        if (typeof base !== "object" || base === null)
            return override;
        if (typeof override !== "object")
            return base;
        const out = {};
        for (const k in base)
            out[k] = base[k];
        for (const k in override) {
            if (k === "_comment" || k === "_comments")
                continue;
            if (k in base)
                out[k] = _merge(base[k], override[k]);
            else
                out[k] = override[k];
        }
        return out;
    }

    function _parse(raw: string): void {
        if (!raw || raw.trim() === "") {
            _user = ({});
            return;
        }
        try {
            const parsed = Jsonc.parse(raw);
            _user = (parsed && typeof parsed === "object" && !Array.isArray(parsed)) ? parsed : ({});
        } catch (e) {
            console.warn("Keybinds: failed to parse keybinds.json:", e);
        }
    }

    function _comboFromString(str): var {
        if (typeof str !== "string")
            return null;
        const raw = str.trim();
        if (raw === "" || raw.toLowerCase() === "none")
            return null;
        if (_comboCache[raw] !== undefined)
            return _comboCache[raw];
        const parts = raw.split("+").map(p => p.trim()).filter(p => p.length > 0);
        if (parts.length === 0)
            return null;
        const keyName = parts[parts.length - 1];
        let mods = 0;
        for (let i = 0; i < parts.length - 1; i++) {
            const m = parts[i].toLowerCase();
            if (m === "shift")
                mods |= Qt.ShiftModifier;
            else if (m === "ctrl" || m === "control")
                mods |= Qt.ControlModifier;
            else if (m === "alt")
                mods |= Qt.AltModifier;
            else if (m === "meta" || m === "super" || m === "win")
                mods |= Qt.MetaModifier;
        }
        let key = -1;
        const lower = keyName.toLowerCase();
        if (lower in _keyMap)
            key = _keyMap[lower];
        else if (keyName.length === 1)
            key = keyName.toUpperCase().charCodeAt(0);
        const result = key >= 0 ? { key: key, mods: mods } : null;
        _comboCache[raw] = result;
        return result;
    }

    function matches(panel: string, action: string, event: var): bool {
        if (!event || !panels)
            return false;
        const p = panels[panel];
        if (!p)
            return false;
        const value = p[action];
        if (value === undefined || value === null)
            return false;
        const combos = Array.isArray(value) ? value : [value];
        let actualKey = event.key;
        let actualMods = event.modifiers & _modMask;
        if (actualKey === Qt.Key_Backtab) {
            actualKey = Qt.Key_Tab;
            actualMods |= Qt.ShiftModifier;
        }
        for (let i = 0; i < combos.length; i++) {
            const combo = _comboFromString(combos[i]);
            if (combo && combo.key === actualKey && combo.mods === actualMods)
                return true;
        }
        return false;
    }

    function isClose(panel: string, event: var): bool {
        return matches(panel, "close", event) || matches("global", "close", event);
    }

    function barAction(module: string, gesture: string): string {
        if (!bar)
            return "none";
        const m = bar[module];
        if (!m)
            return "none";
        const value = m[gesture];
        return (typeof value === "string" && value.length > 0) ? value : "none";
    }
}
