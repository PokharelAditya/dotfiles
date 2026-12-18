pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property date date: clock.date
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool audioReady: !!sink?.ready && !!sink?.audio
    readonly property bool micReady: !!source?.ready && !!source?.audio
    readonly property int volume: audioReady ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: audioReady && sink.audio.muted
    readonly property bool micMuted: micReady && source.audio.muted

    readonly property UPowerDevice battery: UPower.devices.values.find(d => d.isLaptopBattery && d.isPresent) ?? UPower.displayDevice
    readonly property bool batteryPresent: !!battery?.ready && battery.isPresent
    readonly property int batteryPercent: batteryPresent ? Math.round(battery.percentage * 100) : 0
    readonly property bool charging: batteryPresent && battery.state === UPowerDeviceState.Charging
    readonly property bool onBattery: UPower.onBattery
    readonly property bool batteryCritical: batteryPresent && onBattery && batteryPercent <= Settings.criticalBattery
    readonly property string batteryIcon: {
        if (!onBattery)
            return charging ? "" : "";
        const icons = ["", "", "", "", ""];
        return icons[Math.min(4, Math.floor(batteryPercent / 21))];
    }
    readonly property string batteryTooltip: {
        if (!batteryPresent)
            return "Battery unavailable";
        const state = charging ? "Charging" : onBattery ? "On battery" : "Plugged in";
        const seconds = charging ? battery.timeToFull : battery.timeToEmpty;
        let result = state + " · " + batteryPercent + "%";
        if (seconds > 0)
            result += "\n" + duration(seconds) + (charging ? " until full" : " remaining");
        if (battery.healthSupported)
            result += "\nBattery health · " + Math.round(battery.healthPercentage * 100) + "%";
        return result;
    }

    // Discover once, then read sysfs without spawning polling processes.
    property string backlightDevice: ""
    property int pendingBrightness: 0
    readonly property bool brightnessReady: backlightDevice !== "" && brightnessFile.loaded && maxBrightnessFile.loaded
    readonly property int brightness: {
        if (!brightnessReady)
            return 0;
        const maximum = Number(maxBrightnessFile.text().trim());
        return maximum > 0 ? Math.round(Number(brightnessFile.text().trim()) * 100 / maximum) : 0;
    }

    function duration(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? hours + "h " + minutes % 60 + "m" : minutes + "m";
    }

    function adjustVolume(steps: int): void {
        if (!audioReady)
            return;
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + steps * Settings.volumeStep / 100));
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

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n !== null)
    }

    Process {
        command: ["brightnessctl", "--class=backlight", "--machine-readable"]
        running: Settings.showBrightness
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
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/brightness" : ""
        printErrors: false
    }

    FileView {
        id: maxBrightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/max_brightness" : ""
        printErrors: false
    }

    Timer {
        interval: 2500
        repeat: true
        running: root.backlightDevice !== ""
        onTriggered: brightnessFile.reload()
    }

    Timer {
        id: brightnessDebounce
        interval: 50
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
