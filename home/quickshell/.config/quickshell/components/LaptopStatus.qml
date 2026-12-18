pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import ".."

Row {
    id: root

    property bool compact: false
    property bool showDate: false
    spacing: 2

    BarButton {
        text: root.showDate ? Qt.formatDateTime(Desktop.date, Settings.dateFormat) : Qt.formatDateTime(Desktop.date, Settings.timeFormat)
        foreground: Theme.foreground
        tooltip: Qt.formatDateTime(Desktop.date, "dddd, dd MMMM yyyy") + "\nClick to switch between time and date"
        onClicked: button => {
            if (button === Qt.LeftButton)
                root.showDate = !root.showDate;
        }
    }

    Item {
        width: 13
        height: Settings.workspaceHeight
        visible: Settings.showBattery || Settings.showBrightness || Settings.showAudio || Settings.showMicrophone
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 14
            color: Theme.separator
        }
    }

    BarButton {
        visible: Settings.showBattery && Desktop.batteryPresent
        icon: Desktop.batteryIcon
        text: Desktop.batteryPercent + "%"
        iconColor: Desktop.batteryCritical ? Theme.critical : Desktop.charging ? Theme.accent : Theme.muted
        foreground: Desktop.batteryCritical ? Theme.critical : Theme.foreground
        tooltip: Desktop.batteryTooltip
        interactive: false
    }

    BarButton {
        visible: Settings.showBrightness && Desktop.brightnessReady
        icon: "󰃠"
        text: root.compact ? "" : Desktop.brightness + "%"
        tooltip: "Brightness · " + Desktop.brightness + "%\nScroll to adjust by " + Settings.brightnessStep + "%"
        scrollable: true
        interactive: false
        onScrolled: steps => Desktop.adjustBrightness(steps)
    }

    BarButton {
        visible: Settings.showAudio
        icon: !Desktop.audioReady || Desktop.muted ? "󰝟" : Desktop.volume > 50 ? "󰕾" : Desktop.volume > 0 ? "󰖀" : "󰕿"
        text: root.compact ? "" : !Desktop.audioReady ? "—" : Desktop.muted ? "" : Desktop.volume + "%"
        iconColor: Desktop.muted ? Theme.subtle : Theme.muted
        tooltip: !Desktop.audioReady ? "Audio output unavailable" : (Desktop.sink.description || "Audio output") + "\n" + (Desktop.muted ? "Muted" : Desktop.volume + "%") + " · scroll to adjust\nLeft: mixer · Right or middle: mute"
        scrollable: Desktop.audioReady
        onScrolled: steps => Desktop.adjustVolume(steps)
        onClicked: button => {
            if (button === Qt.LeftButton)
                Quickshell.execDetached(Settings.audioMixerCommand);
            else
                Desktop.toggleMute(false);
        }
    }

    BarButton {
        visible: Settings.showMicrophone && Desktop.micReady
        icon: Desktop.micMuted ? "󰍭" : "󰍬"
        iconColor: Desktop.micMuted ? Theme.subtle : Theme.muted
        tooltip: (Desktop.source?.description || "Microphone") + "\n" + (Desktop.micMuted ? "Muted" : "Unmuted") + " · click to toggle"
        onClicked: button => {
            if (button === Qt.LeftButton || button === Qt.RightButton)
                Desktop.toggleMute(true);
        }
    }
}
