pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Live-reloaded palette from ~/.config/quickshell/colors.json
    // (Matugen template: ~/.config/skwd-wall-v2/matugen/custom/quickshell.json)
    property var _palette: ({})

    FileView {
        id: colorFile
        path: Qt.resolvedUrl("colors.json").toString().replace(/^file:\/\//, "")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._parseColors(text())
    }

    // Allow JSONC-style // and /* */ comments in Matugen-rendered palettes
    function _stripJsonComments(raw: string): string {
        let out = "";
        let inString = false;
        let escaped = false;
        for (let i = 0; i < raw.length; i++) {
            const ch = raw[i];
            if (inString) {
                out += ch;
                if (escaped)
                    escaped = false;
                else if (ch === "\\")
                    escaped = true;
                else if (ch === "\"")
                    inString = false;
                continue;
            }
            if (ch === "\"") {
                inString = true;
                out += ch;
                continue;
            }
            if (ch === "/" && raw[i + 1] === "/") {
                while (i < raw.length && raw[i] !== "\n")
                    i++;
                out += "\n";
                continue;
            }
            if (ch === "/" && raw[i + 1] === "*") {
                i += 2;
                while (i < raw.length && !(raw[i] === "*" && raw[i + 1] === "/"))
                    i++;
                i++;
                continue;
            }
            out += ch;
        }
        return out;
    }

    function _parseColors(raw: string): void {
        if (!raw || raw.trim() === "")
            return;
        try {
            const parsed = JSON.parse(_stripJsonComments(raw));
            if (parsed && typeof parsed === "object")
                _palette = parsed;
        } catch (e) {
            console.warn("Theme: failed to parse colors.json:", e);
        }
    }

    function _c(key: string, fallback: string): color {
        const val = _palette[key];
        return (typeof val === "string" && val.length > 0) ? val : fallback;
    }

    // Core palette tokens
    readonly property color background: _c("background", "#0d0f08")
    readonly property color surface: _c("surface", "#171a11")
    readonly property color surfaceHigh: _c("surfaceHigh", "#25291d")
    readonly property color foreground: _c("foreground", "#e3e3d7")
    readonly property color muted: _c("muted", "#c6c8b9")
    readonly property color subtle: _c("subtle", "#868b7c")
    readonly property color accent: _c("accent", "#b7d085")
    readonly property color accentDim: _c("accentDim", "#7c9b3c")
    readonly property color accentText: _c("accentText", "#253600")
    readonly property color secondary: _c("secondary", "#c2c9ad")
    readonly property color tertiary: _c("tertiary", "#a0d0c5")
    readonly property color warning: _c("warning", "#e7c88d")
    readonly property color critical: _c("critical", "#ffb4ab")
    readonly property color criticalContainer: _c("criticalContainer", "#521c18")
    readonly property color black: _c("black", "#000000")
    readonly property color transparent: "transparent"

    // Opacities (panelOpacity matches kitty's 0.69 background_opacity)
    readonly property real panelOpacity: 0.69
    readonly property real expandedOpacity: 0.78
    readonly property real popupOpacity: 0.86
    readonly property real lockScrimOpacity: 0.34
    readonly property real lockCardOpacity: 0.66
    readonly property real disabledOpacity: 0.42
    readonly property real pressedScale: 0.94

    // Surfaces & borders
    readonly property color panel: Qt.alpha(background, panelOpacity)
    readonly property color expandedPanel: Qt.alpha(background, expandedOpacity)
    readonly property color popup: Qt.alpha(background, popupOpacity)
    readonly property color border: Qt.alpha(accent, 0.22)
    readonly property color borderStrong: Qt.alpha(accent, 0.38)
    readonly property color popupBorder: Qt.alpha(accent, 0.28)
    readonly property color separator: Qt.alpha(muted, 0.16)
    readonly property color hover: Qt.alpha(foreground, 0.09)
    readonly property color pressed: Qt.alpha(accent, 0.18)
    readonly property color chipSurface: Qt.alpha(foreground, 0.07)
    readonly property color chipActive: Qt.alpha(accent, 0.22)
    readonly property color inputSurface: Qt.alpha(black, 0.32)
    readonly property color sliderTrack: Qt.alpha(foreground, 0.15)
    readonly property color sliderFill: accent

    // Workspaces (distinct tones for normal vs special workspaces in both active & inactive states)
    readonly property color workspaceContainer: Qt.alpha(black, 0.22)
    readonly property color workspaceInactive: Qt.alpha(surfaceHigh, 0.52)
    readonly property color workspaceInactiveHover: Qt.alpha(surfaceHigh, 0.88)
    readonly property color workspaceInactiveText: Qt.alpha(foreground, 0.60)
    readonly property color workspaceActive: Qt.alpha(accent, 0.90)
    readonly property color workspaceActiveText: accentText
    readonly property color workspaceSpecial: Qt.alpha(tertiary, 0.24)
    readonly property color workspaceSpecialHover: Qt.alpha(tertiary, 0.42)
    readonly property color workspaceSpecialBorder: Qt.alpha(tertiary, 0.48)
    readonly property color workspaceSpecialText: tertiary
    readonly property color workspaceSpecialActive: Qt.alpha(tertiary, 0.92)
    readonly property color workspaceSpecialActiveText: background

    // Power, recording & notification tones
    readonly property color dangerSurface: Qt.alpha(critical, 0.16)
    readonly property color dangerBorder: Qt.alpha(critical, 0.45)
    readonly property color recording: _c("recording", "#ffb4ab")

    // Glass lock screen tones
    readonly property color lockScrim: Qt.alpha(background, lockScrimOpacity)
    readonly property color lockCard: Qt.alpha(background, lockCardOpacity)
    readonly property color lockCardBorder: Qt.alpha(accent, 0.28)
    readonly property color lockInput: Qt.alpha(black, 0.34)
    readonly property color lockError: critical

    // Typography: Cantarell everywhere for UI, Symbols Nerd Font for icons
    readonly property string fontFamily: "Cantarell"
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string emojiFont: "Noto Color Emoji"
}
