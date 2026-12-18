pragma Singleton

import QtQuick
import Quickshell

Singleton {
    // All shell colours and opacity values live here. Initial palette matches
    // kitty/themes/skwd-matugen.tinted.conf; no external theme files are written.
    readonly property color background: "#0d0f08"
    readonly property color foreground: "#e3e3d7"
    readonly property color muted: "#c6c8b9"
    readonly property color subtle: "#74786c"
    readonly property color accent: "#b7d085"
    readonly property color accentText: "#253600"
    readonly property color warning: "#e7c88d"
    readonly property color critical: "#ffb4ab"
    readonly property color black: "#000000"
    readonly property color transparent: "transparent"

    readonly property real panelOpacity: 0.69
    readonly property real popupOpacity: 0.97
    readonly property real disabledOpacity: 0.42
    readonly property real pressedScale: 0.94

    readonly property color panel: Qt.alpha(background, panelOpacity)
    readonly property color popup: Qt.alpha(background, popupOpacity)
    readonly property color border: Qt.alpha(accent, 0.23)
    readonly property color popupBorder: Qt.alpha(accent, 0.30)
    readonly property color separator: Qt.alpha(muted, 0.18)
    readonly property color hover: Qt.alpha(foreground, 0.08)
    readonly property color pressed: Qt.alpha(accent, 0.16)
    readonly property color workspaceSurface: Qt.alpha(black, 0.16)
    readonly property color workspaceActive: accent
    readonly property color workspaceActiveText: accentText
    readonly property color workspaceText: muted
    readonly property color workspaceSpecial: Qt.alpha(accent, 0.09)
    readonly property color workspaceUrgent: Qt.alpha(critical, 0.22)
    readonly property color occupancy: Qt.alpha(accent, 0.65)

    readonly property string fontFamily: "FiraCode Nerd Font"
    readonly property string iconFont: "FiraCode Nerd Font"
}
