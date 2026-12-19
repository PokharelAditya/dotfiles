pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Singleton {
    id: root

    // Clock
    readonly property date date: clock.date

    // Audio (PipeWire)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool audioReady: !!sink?.ready && !!sink?.audio
    readonly property bool micReady: !!source?.ready && !!source?.audio
    readonly property int volume: audioReady ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: audioReady && sink.audio.muted
    readonly property bool micMuted: micReady && source.audio.muted

    readonly property string audioDeviceHint: {
        if (!audioReady)
            return "";
        const props = sink.properties ?? ({});
        return [
            props["device.icon-name"] ?? "",
            props["device.form-factor"] ?? "",
            props["device.bus"] ?? "",
            sink.name ?? "",
            sink.description ?? "",
            sink.nickname ?? ""
        ].join(" ").toLowerCase();
    }

    readonly property string audioIcon: {
        if (!audioReady || muted)
            return "󰝟";
        const hint = audioDeviceHint;
        if (hint.includes("headset") || hint.includes("hands-free") || hint.includes("handsfree"))
            return "󰋎";
        if (hint.includes("headphone") || hint.includes("earphone") || hint.includes("buds") || hint.includes("airpod"))
            return "󰋋";
        if (hint.includes("bluez") || hint.includes("bluetooth"))
            return "󰂯";
        if (volume > 60)
            return "󰕾";
        if (volume > 20)
            return "󰖀";
        if (volume > 0)
            return "󰕿";
        return "󰝟";
    }

    readonly property string micIcon: micMuted ? "󰍭" : "󰍬"

    // Temporary OSD expansion flags (ignoring initial startup bindings)
    property bool _startupSettled: false
    property int _lastVolume: -1
    property bool _lastMuted: false
    property bool volumeOsdActive: false

    Timer {
        interval: 800
        running: true
        onTriggered: {
            root._lastVolume = root.volume;
            root._lastMuted = root.muted;
            root._lastBrightness = root.brightness;
            root._startupSettled = true;
        }
    }

    onVolumeChanged: {
        if (!audioReady || !_startupSettled)
            return;
        if (volume !== _lastVolume) {
            _lastVolume = volume;
            volumeOsdActive = true;
            volumeOsdTimer.restart();
        }
    }

    onMutedChanged: {
        if (!audioReady || !_startupSettled)
            return;
        if (muted !== _lastMuted) {
            _lastMuted = muted;
            volumeOsdActive = true;
            volumeOsdTimer.restart();
        }
    }

    Timer {
        id: volumeOsdTimer
        interval: Settings.osdHoldMs
        onTriggered: root.volumeOsdActive = false
    }

    // Battery (UPower)
    readonly property UPowerDevice battery: UPower.devices.values.find(d => d.isLaptopBattery && d.isPresent) ?? UPower.displayDevice
    readonly property bool batteryPresent: !!battery?.ready && battery.isPresent
    readonly property int batteryPercent: batteryPresent ? Math.round(battery.percentage * 100) : 0
    readonly property bool onBattery: UPower.onBattery
    readonly property bool charging: batteryPresent && battery.state === UPowerDeviceState.Charging
    readonly property bool pluggedFull: batteryPresent && !onBattery && !charging
    readonly property bool discharging: batteryPresent && onBattery && !charging
    readonly property bool batteryCritical: discharging && batteryPercent <= Settings.criticalBattery

    readonly property string batteryIcon: {
        if (charging)
            return "󰂄";
        if (pluggedFull)
            return "";
        const icons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(0, Math.min(9, Math.floor(batteryPercent / 10)))];
    }

    readonly property string batteryTooltip: {
        if (!batteryPresent)
            return "Battery unavailable";
        const state = charging ? "Charging" : discharging ? "On battery" : "Plugged in (Full)";
        const seconds = charging ? battery.timeToFull : battery.timeToEmpty;
        let result = state + " · " + batteryPercent + "%";
        if (seconds > 0)
            result += "\n" + duration(seconds) + (charging ? " until full" : " remaining");
        if (battery.healthSupported)
            result += "\nHealth · " + Math.round(battery.healthPercentage * 100) + "%";
        return result;
    }

    // Backlight (sysfs via FileView + brightnessctl)
    property string backlightDevice: ""
    property int pendingBrightness: 0
    property bool _brightnessInitialized: false
    property int _lastBrightness: -1
    property bool brightnessOsdActive: false

    readonly property bool brightnessReady: backlightDevice !== "" && brightnessFile.loaded && maxBrightnessFile.loaded
    readonly property int brightness: {
        if (!brightnessReady)
            return 0;
        const maximum = Number(maxBrightnessFile.text().trim());
        return maximum > 0 ? Math.max(0, Math.min(100, Math.round(Number(brightnessFile.text().trim()) * 100 / maximum))) : 0;
    }

    readonly property string brightnessIcon: {
        if (brightness <= 25)
            return "󰃞";
        if (brightness <= 65)
            return "󰃟";
        return "󰃠";
    }

    onBrightnessChanged: {
        if (!brightnessReady || !_startupSettled)
            return;
        if (brightness !== _lastBrightness) {
            _lastBrightness = brightness;
            brightnessOsdActive = true;
            brightnessOsdTimer.restart();
        }
    }

    Timer {
        id: brightnessOsdTimer
        interval: Settings.osdHoldMs
        onTriggered: root.brightnessOsdActive = false
    }

    function duration(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? hours + "h " + (minutes % 60) + "m" : minutes + "m";
    }

    function adjustVolume(steps: int): void {
        if (!audioReady)
            return;
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + steps * Settings.volumeStep / 100));
    }

    function setVolumePercent(percent: real): void {
        if (!audioReady)
            return;
        sink.audio.volume = Math.max(0, Math.min(1, percent / 100));
        if (sink.audio.muted && percent > 0)
            sink.audio.muted = false;
    }

    function toggleMute(microphone: bool): void {
        const node = microphone ? source : sink;
        if (node?.ready && node.audio)
            node.audio.muted = !node.audio.muted;
    }

    function adjustBrightness(steps: int): void {
        if (!brightnessReady)
            return;
        pendingBrightness += steps;
        brightnessDebounce.restart();
    }

    function setBrightnessPercent(percent: int): void {
        if (!brightnessReady)
            return;
        const clamped = Math.max(1, Math.min(100, Math.round(percent)));
        brightnessSetter.exec(["brightnessctl", "--device=" + root.backlightDevice, "set", clamped + "%"]);
    }

    SystemClock {
        id: clock
        precision: ShellState.locked ? SystemClock.Seconds : SystemClock.Minutes
    }

    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n !== null)
    }

    Process {
        command: ["brightnessctl", "--class=backlight", "--machine-readable"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split(",");
                if (fields.length >= 5 && /^[A-Za-z0-9_.:-]+$/.test(fields[0]))
                    root.backlightDevice = fields[0];
            }
        }
    }

    FileView {
        id: brightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/actual_brightness" : ""
        printErrors: false
    }

    FileView {
        id: maxBrightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/max_brightness" : ""
        printErrors: false
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.backlightDevice !== "" && !ShellState.locked
        onTriggered: brightnessFile.reload()
    }

    Timer {
        id: brightnessDebounce
        interval: 45
        onTriggered: {
            if (brightnessSetter.running) {
                restart();
                return;
            }
            const change = root.pendingBrightness * Settings.brightnessStep;
            root.pendingBrightness = 0;
            if (change !== 0)
                brightnessSetter.exec(["brightnessctl", "--device=" + root.backlightDevice, "--min-value=1", "set", Math.abs(change) + (change > 0 ? "%+" : "%-")]);
        }
    }

    Process {
        id: brightnessSetter
        onExited: (exitCode, exitStatus) => {
            brightnessFile.reload();
            if (exitCode !== 0)
                console.warn("Could not change backlight brightness; check brightnessctl permissions.");
        }
    }
}
