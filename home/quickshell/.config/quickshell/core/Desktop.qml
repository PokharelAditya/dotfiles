pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import ".."

Singleton {
    id: root

    // Clock
    readonly property date date: clock.date

    // === UNIFIED MOUSE / TOUCHPAD WHEEL HELPERS ===
    // Hyprland setup: mouse (natural_scroll=false, scroll_factor=2),
    // touchpad (natural_scroll=true, scroll_factor=0.25).
    function isTouchpadWheel(event: var): bool {
        if (!event)
            return false;
        // On Wayland/Qt, mouse wheels have NoScrollPhase and angleDelta multiples of 120
        // (even though Qt reports a generic "touchpad" QPointingDevice for all wl_pointer events).
        // Touchpads carry scroll phases (Begin/Update/End) and smooth fractional deltas.
        if (event.phase !== undefined && event.phase !== Qt.NoScrollPhase)
            return true;
        const ax = Math.abs(event.angleDelta?.x ?? 0);
        const ay = Math.abs(event.angleDelta?.y ?? 0);
        if (ay > 0 && ay % 120 === 0)
            return false;
        if (ax > 0 && ax % 120 === 0)
            return false;
        if (event.pixelDelta && (event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0))
            return true;
        return (ax > 0 || ay > 0);
    }

    // For Volume / Brightness / Kbd Backlight / App Volume:
    // - Mouse: 1 notch = +/- mouseStep (wheel UP = +, wheel DOWN = -)
    // - Touchpad horizontal: left swipe (angleDelta.x < 0) = -, right swipe = +
    // - Touchpad vertical: opposite of Hyprland natural scroll -> swipe UP = +, swipe DOWN = -
    function consumeLevelWheel(event: var, state: var, mouseStep: int, tpStep: int, tpThreshold: real): int {
        if (!event)
            return 0;
        if (!isTouchpadWheel(event)) {
            const raw = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            if (raw > 0)
                return mouseStep;
            if (raw < 0)
                return -mouseStep;
            return 0;
        }
        const px = event.pixelDelta?.x ?? 0;
        const py = event.pixelDelta?.y ?? 0;
        const ax = event.angleDelta?.x ?? 0;
        const ay = event.angleDelta?.y ?? 0;
        const usePx = (px !== 0 || py !== 0);
        const horizontal = usePx ? (Math.abs(px) >= Math.abs(py)) : (Math.abs(ax) >= Math.abs(ay));
        const mag = usePx
            ? Math.abs(horizontal ? px : py)
            : Math.abs(horizontal ? ax : ay) / 3.0;
        if (mag === 0)
            return 0;
        // Direction from angleDelta (well-defined Qt sign), magnitude from pixelDelta when present:
        // horizontal: negative x = left swipe = minus; vertical: negative y = up swipe = plus (opposite of natural scroll)
        let sign = 0;
        if (horizontal) {
            if (ax > 0) sign = 1;
            else if (ax < 0) sign = -1;
            else if (px > 0) sign = 1;
            else if (px < 0) sign = -1;
        } else {
            if (ay > 0) sign = -1;
            else if (ay < 0) sign = 1;
            else if (py > 0) sign = -1;
            else if (py < 0) sign = 1;
        }
        if (sign === 0)
            return 0;
        const thresh = usePx ? tpThreshold : (tpThreshold * 8.0);
        state.acc = (state.acc || 0) + sign * mag;
        const steps = Math.trunc(state.acc / thresh);
        if (steps !== 0) {
            state.acc -= steps * thresh;
            return steps * tpStep;
        }
        return 0;
    }

    // Audio (PipeWire)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool audioReady: !!sink?.ready && !!sink?.audio
    readonly property bool micReady: !!source?.ready && !!source?.audio
    readonly property int volume: audioReady ? Math.max(0, Math.min(100, Math.round(sink.audio.volume * 100))) : 0
    readonly property bool muted: audioReady && sink.audio.muted
    readonly property bool micMuted: micReady && source.audio.muted

    readonly property string audioDeviceHint: {
        if (!audioReady)
            return "";
        const props = sink.properties ?? ({});
        return [
            props["device.icon-name"] ?? "",
            props["device.icon_name"] ?? "",
            props["device.form-factor"] ?? "",
            props["device.form_factor"] ?? "",
            props["device.bus"] ?? "",
            props["device.api"] ?? "",
            props["node.name"] ?? "",
            props["node.description"] ?? "",
            props["node.nick"] ?? "",
            props["device.description"] ?? "",
            props["device.product.name"] ?? "",
            sink.name ?? "",
            sink.description ?? "",
            sink.nickname ?? ""
        ].join(" ").toLowerCase();
    }

    readonly property bool isBluetoothAudio: {
        const hint = audioDeviceHint;
        return hint.includes("bluez") || hint.includes("bluetooth");
    }

    readonly property bool isExplicitSpeaker: {
        if (!audioReady)
            return false;
        const props = sink.properties ?? ({});
        const ff = String(props["device.form-factor"] ?? props["device.form_factor"] ?? "").toLowerCase();
        const ic = String(props["device.icon-name"] ?? props["device.icon_name"] ?? "").toLowerCase();
        const desc = String(sink.description ?? sink.nickname ?? "").toLowerCase();
        if (ff === "speaker" || ff === "internal" || ff === "hifi" || ff === "tv")
            return true;
        if (ic.includes("speaker") && !ic.includes("headphone") && !ic.includes("headset"))
            return true;
        if ((desc.includes("speaker") || desc.includes("soundbar")) && !desc.includes("headphone") && !desc.includes("headset"))
            return true;
        return false;
    }

    readonly property bool isHeadphones: {
        if (!audioReady)
            return false;
        const hint = audioDeviceHint;
        if (hint.includes("headphone") || hint.includes("headset") || hint.includes("hands-free")
            || hint.includes("handsfree") || hint.includes("earphone") || hint.includes("earbud")
            || hint.includes("buds") || hint.includes("airpod") || hint.includes("audio-head"))
            return true;
        if (isBluetoothAudio && !isExplicitSpeaker)
            return true;
        return false;
    }

    readonly property string audioDeviceLabel: {
        if (!audioReady)
            return "Audio";
        return sink.nickname || sink.description || (isHeadphones ? "Headphones" : "Speakers");
    }

    // Proper device-aware icons including distinct muted cut icons:
    // - Headphones / BT Headphones: 󰋋 (active) / 󰟎 (headphones cut when muted or 0%)
    // - Speakers: 󰕾 / 󰖀 / 󰕿 (active) / 󰸈 (speaker cut when muted or 0%)
    readonly property string audioIcon: {
        if (!audioReady)
            return "󰸈";
        if (isHeadphones)
            return (muted || volume === 0) ? "󰟎" : "󰋋";
        if (muted || volume === 0)
            return "󰸈";
        if (volume > 60)
            return "󰕾";
        if (volume > 20)
            return "󰖀";
        return "󰕿";
    }

    readonly property string micIcon: micMuted ? "󰍭" : "󰍬"

    // Track settled startup so initial bindings never flash an OSD pill
    property bool _startupSettled: false
    property int _lastVolume: -1
    property bool _lastMuted: false
    property int _lastBrightness: -1
    property int _pendingBrightnessTarget: -1
    property int _maxBrightness: 100
    property bool brightnessReady: false
    property int brightness: 0

    Timer {
        interval: 900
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
            ShellState.triggerVolumeFocus();
        }
    }

    onMutedChanged: {
        if (!audioReady || !_startupSettled)
            return;
        if (muted !== _lastMuted) {
            _lastMuted = muted;
            ShellState.triggerVolumeFocus();
        }
    }

    // === BATTERY (sysfs ground-truth via udevadm + UPower fallback for health/time estimates) ===
    // On some ASUS laptops / UPower 1.91.x, UPower.onBattery and DisplayDevice can stay stale
    // after unplugging. Watching kernel power_supply events via the shared udevadm monitor
    // gives instant (<5ms), zero-polling plug/unplug detection while keeping UPower metadata.
    readonly property UPowerDevice battery: {
        const list = UPower.devices.values;
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (d && d.isLaptopBattery && d.isPresent)
                return d;
        }
        return UPower.displayDevice;
    }
    property int _sysAcOnline: -1 // -1 = unknown, 0 = unplugged, 1 = AC online
    property string _sysBatStatus: "" // "Charging" | "Discharging" | "Full" | "Not charging"
    property int _sysBatPercent: -1
    property string _sysBatName: "BAT1"
    property int _sysBatteryHealth: -1

    readonly property bool batteryPresent: (!!battery?.ready && battery.isPresent) || _sysBatPercent >= 0
    readonly property int batteryPercent: {
        if (_sysBatPercent >= 0)
            return Math.max(0, Math.min(100, _sysBatPercent));
        return (!!battery?.ready && battery.isPresent)
            ? Math.max(0, Math.min(100, Math.round(battery.percentage * 100)))
            : 0;
    }
    readonly property bool onBattery: {
        if (!batteryPresent)
            return false;
        // 1) Kernel power_supply status is ground truth (instant on plug/unplug)
        const raw = _sysBatStatus.trim().toLowerCase();
        if (raw === "discharging")
            return true;
        if (_sysAcOnline === 0)
            return true;
        if (_sysAcOnline === 1)
            return false;
        // 2) Fallback to UPower device state when sysfs has not reported yet
        if (raw === "charging" || raw === "full")
            return false;
        const st = battery?.state ?? UPowerDeviceState.Unknown;
        if (st === UPowerDeviceState.Discharging || st === UPowerDeviceState.Empty || st === UPowerDeviceState.PendingDischarge)
            return true;
        if (st === UPowerDeviceState.Charging || st === UPowerDeviceState.FullyCharged || st === UPowerDeviceState.PendingCharge)
            return false;
        return UPower.onBattery;
    }
    readonly property bool acConnected: batteryPresent && !onBattery
    // Exact 3 states:
    // 1) Plug icon ONLY when AC connected AND 100% -> "AC"
    // 2) Lightning bolt icon ONLY when AC connected AND < 100% -> "Charging"
    // 3) Battery level icons + % ONLY when AC not connected -> "Discharging"
    readonly property bool pluggedFull: acConnected && batteryPercent >= 100
    readonly property bool charging: acConnected && batteryPercent < 100
    readonly property bool discharging: batteryPresent && !acConnected
    readonly property bool batteryCritical: discharging && batteryPercent <= Settings.criticalBattery

    readonly property string batteryNativePath: {
        const upath = battery?.nativePath ? String(battery.nativePath) : "";
        return upath !== "" ? upath : _sysBatName;
    }

    function _refreshPowerSupply(): void {
        powerSupplyProbe.exec([
            "sh", "-c",
            "ac=0; found_ac=0; bat=''; status=''; cap=''; " +
            "for p in /sys/class/power_supply/*; do " +
            "  [ -r \"$p/type\" ] || continue; " +
            "  t=\"$(cat \"$p/type\" 2>/dev/null)\"; " +
            "  if [ \"$t\" = 'Mains' ] || [ \"$t\" = 'USB' ]; then " +
            "    found_ac=1; [ \"$(cat \"$p/online\" 2>/dev/null)\" = '1' ] && ac=1; " +
            "  elif [ \"$t\" = 'Battery' ] && [ -z \"$bat\" ] && [ -r \"$p/capacity\" ]; then " +
            "    bat=\"${p##*/}\"; " +
            "    status=\"$(cat \"$p/status\" 2>/dev/null)\"; " +
            "    cap=\"$(cat \"$p/capacity\" 2>/dev/null)\"; " +
            "  fi; " +
            "done; " +
            "printf '%s|%s|%s|%s\\n' \"$found_ac:$ac\" \"$bat\" \"$status\" \"$cap\""
        ]);
    }

    Process {
        id: powerSupplyProbe
        onExited: (code, status) => {
            if (root._pendingPowerRefresh) {
                root._pendingPowerRefresh = false;
                root._refreshPowerSupply();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                if (parts.length < 4)
                    return;
                const acParts = parts[0].split(":");
                if (acParts.length === 2 && acParts[0] === "1")
                    root._sysAcOnline = parseInt(acParts[1], 10);
                if (parts[1])
                    root._sysBatName = parts[1];
                if (parts[2])
                    root._sysBatStatus = parts[2];
                const cap = parseInt(parts[3], 10);
                if (!isNaN(cap) && cap >= 0 && cap <= 100)
                    root._sysBatPercent = cap;
            }
        }
    }
    property bool _pendingPowerRefresh: false
    function _queuePowerSupplyRefresh(): void {
        if (powerSupplyProbe.running) {
            _pendingPowerRefresh = true;
            return;
        }
        _refreshPowerSupply();
    }
    Timer {
        id: powerRefreshDebounce
        interval: 80
        onTriggered: root._queuePowerSupplyRefresh()
    }
    Connections {
        target: UPower
        function onOnBatteryChanged(): void { powerRefreshDebounce.restart(); }
    }
    // Also refresh power_supply once on unlock (in case charger was unplugged while locked)
    Connections {
        target: ShellState
        function onLockedChanged(): void {
            if (!ShellState.locked)
                powerRefreshDebounce.restart();
        }
    }
    Connections {
        target: root.battery
        function onStateChanged(): void { powerRefreshDebounce.restart(); }
        function onPercentageChanged(): void { powerRefreshDebounce.restart(); }
    }
    Component.onCompleted: _refreshPowerSupply()

    readonly property int batteryHealthPercent: {
        if (batteryPresent && battery.healthSupported && battery.healthPercentage > 0) {
            const raw = battery.healthPercentage;
            // UPower Capacity is 0..100 (e.g. 79.1181), while some bindings normalize to 0..1
            const pct = raw > 1.0 ? raw : (raw * 100.0);
            if (pct > 0 && pct <= 120)
                return Math.round(pct);
        }
        return _sysBatteryHealth;
    }

    readonly property string batteryIcon: {
        if (pluggedFull)
            return "";
        if (charging)
            return "󱐋";
        const icons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(0, Math.min(9, Math.floor(batteryPercent / 10)))];
    }

    readonly property string batteryTooltip: {
        if (!batteryPresent)
            return "Battery unavailable";
        const stateWord = pluggedFull ? "AC" : charging ? "Charging" : "Discharging";
        const seconds = charging ? battery.timeToFull : discharging ? battery.timeToEmpty : 0;
        let result = stateWord + " · " + batteryPercent + "%";
        if (seconds > 0)
            result += "\n" + duration(seconds) + (charging ? " until full" : " remaining");
        if (batteryHealthPercent > 0)
            result += "\nHealth · " + batteryHealthPercent + "%";
        return result;
    }

    // Sysfs fallback for battery health (charge_full/charge_full_design or energy_full/energy_full_design)
    Process {
        id: batHealthProbe
        running: root.batteryNativePath !== ""
        command: [
            "sh", "-c",
            "p=\"/sys/class/power_supply/$1\"; " +
            "if [ -r \"$p/charge_full\" ] && [ -r \"$p/charge_full_design\" ]; then " +
            "  awk -v f=\"$(cat \"$p/charge_full\")\" -v d=\"$(cat \"$p/charge_full_design\")\" 'BEGIN{if(d>0) printf \"%d\", (f*100/d)+0.5}'; " +
            "elif [ -r \"$p/energy_full\" ] && [ -r \"$p/energy_full_design\" ]; then " +
            "  awk -v f=\"$(cat \"$p/energy_full\")\" -v d=\"$(cat \"$p/energy_full_design\")\" 'BEGIN{if(d>0) printf \"%d\", (f*100/d)+0.5}'; " +
            "fi",
            "_", root.batteryNativePath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(text.trim(), 10);
                if (!isNaN(v) && v > 0 && v <= 120)
                    root._sysBatteryHealth = v;
            }
        }
    }

    // === BACKLIGHT (zero-polling udevadm watcher, zero drop-to-0 on reload!) ===
    property string backlightDevice: ""

    readonly property string brightnessIcon: {
        if (brightness <= 25)
            return "󰃞";
        if (brightness <= 65)
            return "󰃟";
        return "󰃠";
    }

    function _parseBrightness(): void {
        if (!backlightDevice)
            return;
        const maxStr = maxBrightnessFile.text().trim();
        const curStr = brightnessFile.text().trim();
        if (maxStr !== "") {
            const parsedMax = Number(maxStr);
            if (!isNaN(parsedMax) && parsedMax > 0)
                _maxBrightness = parsedMax;
        }
        if (curStr === "" || _maxBrightness <= 0)
            return;
        const curVal = Number(curStr);
        if (isNaN(curVal))
            return;
        const nextPct = Math.max(0, Math.min(100, Math.round(curVal * 100 / _maxBrightness)));
        const wasReady = brightnessReady;
        brightnessReady = true;
        // Ignore stale sysfs reads while an optimistic target write is still queued/running
        if (_pendingBrightnessTarget >= 0 || brightnessDebounce.running)
            return;
        if (nextPct !== brightness)
            brightness = nextPct;
        if (!wasReady || !_startupSettled) {
            _lastBrightness = nextPct;
            return;
        }
        if (nextPct !== _lastBrightness) {
            _lastBrightness = nextPct;
            ShellState.triggerBrightnessFocus();
        }
    }

    function duration(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? hours + "h " + (minutes % 60) + "m" : minutes + "m";
    }

    function adjustVolumeBy(deltaPct: int): void {
        if (!audioReady || deltaPct === 0)
            return;
        const nextPct = Math.max(0, Math.min(100, Math.round(sink.audio.volume * 100) + deltaPct));
        sink.audio.volume = nextPct / 100.0;
        if (sink.audio.muted && deltaPct > 0)
            sink.audio.muted = false;
        ShellState.triggerVolumeFocus();
    }

    function adjustVolume(steps: int): void {
        adjustVolumeBy(steps * Keybinds.scroll.volume.mouseStep);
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
        if (node?.ready && node.audio) {
            node.audio.muted = !node.audio.muted;
            if (!microphone)
                ShellState.triggerVolumeFocus();
        }
    }

    function adjustBrightnessBy(deltaPct: int): void {
        if (!brightnessReady || deltaPct === 0)
            return;
        const base = _pendingBrightnessTarget >= 0 ? _pendingBrightnessTarget : brightness;
        const next = Math.max(1, Math.min(100, base + deltaPct));
        if (next !== brightness)
            brightness = next;
        _lastBrightness = brightness;
        _pendingBrightnessTarget = next;
        ShellState.triggerBrightnessFocus();
        brightnessDebounce.restart();
    }

    function adjustBrightness(steps: int): void {
        adjustBrightnessBy(steps * Keybinds.scroll.brightness.mouseStep);
    }

    function setBrightnessPercent(percent: int): void {
        if (!brightnessReady)
            return;
        const clamped = Math.max(1, Math.min(100, Math.round(percent)));
        if (clamped !== brightness)
            brightness = clamped;
        _lastBrightness = clamped;
        _pendingBrightnessTarget = clamped;
        if (!brightnessSetter.running)
            _flushBrightnessTarget();
    }

    function _flushBrightnessTarget(): void {
        if (_pendingBrightnessTarget < 0 || !brightnessReady)
            return;
        const target = _pendingBrightnessTarget;
        _pendingBrightnessTarget = -1;
        brightnessSetter.exec(["brightnessctl", "--device=" + root.backlightDevice, "set", target + "%"]);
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

    // Event-driven kernel backlight + keyboard LED + power_supply watcher (zero polling, <5ms latency!)
    Process {
        id: backlightWatcher
        running: !ShellState.locked
        command: ["udevadm", "monitor", "--kernel", "--subsystem-match=backlight", "--subsystem-match=leds", "--subsystem-match=power_supply"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.includes("change"))
                    return;
                if (line.includes("(backlight)") && root.backlightDevice !== "")
                    brightnessFile.reload();
                else if (line.includes("(leds)") && line.includes("kbd_backlight"))
                    ProfileService.refreshKbdFromSysfs();
                else if (line.includes("(power_supply)"))
                    powerRefreshDebounce.restart();
            }
        }
    }

    FileView {
        id: brightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/actual_brightness" : ""
        printErrors: false
        onLoaded: root._parseBrightness()
    }

    FileView {
        id: maxBrightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/max_brightness" : ""
        printErrors: false
        onLoaded: root._parseBrightness()
    }

    Timer {
        id: brightnessDebounce
        interval: 35
        onTriggered: {
            if (brightnessSetter.running) {
                restart();
                return;
            }
            root._flushBrightnessTarget();
        }
    }

    Process {
        id: brightnessSetter
        onExited: (exitCode, exitStatus) => {
            if (root._pendingBrightnessTarget >= 0) {
                root._flushBrightnessTarget();
                return;
            }
            brightnessFile.reload();
            if (exitCode !== 0)
                console.warn("Could not change backlight brightness; check brightnessctl permissions.");
        }
    }
}
