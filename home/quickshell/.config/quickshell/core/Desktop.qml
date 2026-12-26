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

    // === BATTERY (zero-fork sysfs FileView ground-truth via udevadm + UPower metadata) ===
    // Reading /sys/class/power_supply/*/uevent directly via FileView gives instant, zero-fork,
    // kernel-accurate AC/discharging detection (never stuck on stale UPower.onBattery) while
    // keeping UPower time-to-empty/full estimates.
    readonly property UPowerDevice battery: {
        const list = UPower.devices.values;
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (d && d.isLaptopBattery && d.isPresent)
                return d;
        }
        return UPower.displayDevice;
    }
    property string _sysBatName: ""
    property string _sysAcName: ""
    property string _sysUsb1Name: ""
    property string _sysUsb2Name: ""
    property int _sysAcOnline: -1 // -1 = unknown, 0 = offline, 1 = mains online
    property int _sysUsb1Online: 0
    property int _sysUsb2Online: 0
    property string _sysBatStatus: "" // "Charging" | "Discharging" | "Full" | "Not charging"
    property int _sysBatPercent: -1
    property int _sysBatCurrentNow: -1
    property int _sysBatteryHealth: -1

    readonly property bool _anyExternalPower: _sysAcOnline === 1 || _sysUsb1Online === 1 || _sysUsb2Online === 1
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
        // 1) Explicit kernel discharging status is ALWAYS on battery
        const raw = _sysBatStatus.trim().toLowerCase();
        if (raw === "discharging")
            return true;
        // 2) Mains / active USB-C PD online flags (instant on plug/unplug even before EC updates BAT1/status!)
        if (_anyExternalPower)
            return false;
        if (_sysAcOnline === 0)
            return true;
        // 3) Fallback when AC sysfs hasn't reported yet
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
    // 1) Plug icon when AC connected AND full (100%, Full, or charge-limit held "Not charging") -> "AC"
    // 2) Lightning bolt icon when AC connected AND actively charging (< 100%) -> "Charging"
    // 3) Battery level icon + % whenever NOT plugged in -> "Discharging"
    readonly property bool pluggedFull: acConnected && (
        batteryPercent >= 100
        || _sysBatStatus.trim().toLowerCase() === "full"
        || (_sysBatStatus.trim().toLowerCase() === "not charging" && _sysBatCurrentNow === 0 && batteryPercent >= 50)
    )
    readonly property bool charging: acConnected && !pluggedFull
    readonly property bool discharging: batteryPresent && !acConnected
    readonly property bool batteryCritical: discharging && batteryPercent <= Settings.criticalBattery
    readonly property bool batteryLow: discharging && !batteryCritical && batteryPercent <= 35

    function _parseUevent(raw: string): var {
        const kv = ({});
        if (!raw)
            return kv;
        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            const eq = line.indexOf("=");
            if (eq > 0)
                kv[line.slice(0, eq)] = line.slice(eq + 1).trim();
        }
        return kv;
    }

    function _applyBatUevent(raw: string): void {
        const kv = _parseUevent(raw);
        if (kv["POWER_SUPPLY_STATUS"])
            _sysBatStatus = kv["POWER_SUPPLY_STATUS"];
        const cap = parseInt(kv["POWER_SUPPLY_CAPACITY"] ?? "", 10);
        if (!isNaN(cap) && cap >= 0 && cap <= 100)
            _sysBatPercent = cap;
        const cur = parseInt(kv["POWER_SUPPLY_CURRENT_NOW"] ?? kv["POWER_SUPPLY_POWER_NOW"] ?? "", 10);
        if (!isNaN(cur))
            _sysBatCurrentNow = Math.abs(cur);
        const full = Number(kv["POWER_SUPPLY_CHARGE_FULL"] ?? kv["POWER_SUPPLY_ENERGY_FULL"] ?? 0);
        const design = Number(kv["POWER_SUPPLY_CHARGE_FULL_DESIGN"] ?? kv["POWER_SUPPLY_ENERGY_FULL_DESIGN"] ?? 0);
        if (full > 0 && design > 0) {
            const h = Math.round((full * 100) / design);
            if (h > 0 && h <= 120)
                _sysBatteryHealth = h;
        }
    }

    function _parseUsbAcOnline(raw: string): int {
        const kv = _parseUevent(raw);
        if (kv["POWER_SUPPLY_ONLINE"] !== "1")
            return 0;
        const st = (kv["POWER_SUPPLY_STATUS"] || "").toLowerCase();
        const volt = Number(kv["POWER_SUPPLY_VOLTAGE_NOW"] ?? 0);
        // Only treat USB-C port as AC power when actually sourcing charge (not a passive peripheral)
        if (st === "charging" || volt > 0)
            return 1;
        return 0;
    }

    function _reloadPowerFiles(): void {
        if (_sysBatName !== "")
            batUeventFile.reload();
        if (_sysAcName !== "")
            acUeventFile.reload();
        if (_sysUsb1Name !== "")
            usb1UeventFile.reload();
        if (_sysUsb2Name !== "")
            usb2UeventFile.reload();
    }

    function _schedulePowerRefresh(withSettle: bool): void {
        powerRefreshDebounce.restart();
        if (withSettle)
            powerSettleTimer.restart();
    }

    // One-shot sysfs power_supply device discovery at startup (zero recurring forks!)
    Process {
        id: powerSupplyDiscover
        running: true
        command: [
            "sh", "-c",
            "bat=''; ac=''; u1=''; u2=''; " +
            "for p in /sys/class/power_supply/*; do " +
            "  [ -r \"$p/type\" ] || continue; " +
            "  n=\"${p##*/}\"; t=\"$(cat \"$p/type\" 2>/dev/null)\"; " +
            "  if [ \"$t\" = 'Battery' ] && [ -z \"$bat\" ] && [ -r \"$p/uevent\" ]; then bat=\"$n\"; " +
            "  elif [ \"$t\" = 'Mains' ] && [ -z \"$ac\" ] && [ -r \"$p/uevent\" ]; then ac=\"$n\"; " +
            "  elif [ \"$t\" = 'USB' ] && [ -r \"$p/uevent\" ]; then " +
            "    if [ -z \"$u1\" ]; then u1=\"$n\"; elif [ -z \"$u2\" ]; then u2=\"$n\"; fi; " +
            "  fi; " +
            "done; " +
            "printf '%s|%s|%s|%s\\n' \"$bat\" \"$ac\" \"$u1\" \"$u2\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                if (parts.length < 2)
                    return;
                root._sysBatName = parts[0] || "";
                root._sysAcName = parts[1] || "";
                root._sysUsb1Name = parts[2] || "";
                root._sysUsb2Name = parts[3] || "";
                Qt.callLater(root._reloadPowerFiles);
            }
        }
    }

    FileView {
        id: batUeventFile
        path: root._sysBatName ? ("/sys/class/power_supply/" + root._sysBatName + "/uevent") : ""
        printErrors: false
        onLoaded: root._applyBatUevent(text())
    }

    FileView {
        id: acUeventFile
        path: root._sysAcName ? ("/sys/class/power_supply/" + root._sysAcName + "/uevent") : ""
        printErrors: false
        onLoaded: {
            const kv = root._parseUevent(text());
            if (kv["POWER_SUPPLY_ONLINE"] === "1")
                root._sysAcOnline = 1;
            else if (kv["POWER_SUPPLY_ONLINE"] === "0")
                root._sysAcOnline = 0;
        }
    }

    FileView {
        id: usb1UeventFile
        path: root._sysUsb1Name ? ("/sys/class/power_supply/" + root._sysUsb1Name + "/uevent") : ""
        printErrors: false
        onLoaded: root._sysUsb1Online = root._parseUsbAcOnline(text())
    }

    FileView {
        id: usb2UeventFile
        path: root._sysUsb2Name ? ("/sys/class/power_supply/" + root._sysUsb2Name + "/uevent") : ""
        printErrors: false
        onLoaded: root._sysUsb2Online = root._parseUsbAcOnline(text())
    }

    Timer {
        id: powerRefreshDebounce
        interval: 60
        onTriggered: root._reloadPowerFiles()
    }

    // Secondary settle read 1.2s after plug/unplug (ASUS EC often updates BAT1 status ~1s after ACAD)
    Timer {
        id: powerSettleTimer
        interval: 1200
        onTriggered: root._reloadPowerFiles()
    }

    // Lightweight zero-fork FileView safety heartbeat while bar is visible (guards dropped uevents & % ticks)
    Timer {
        id: powerHeartbeatTimer
        interval: 4000
        repeat: true
        running: StateStore.loaded && ShellState.barsVisible && !ShellState.locked && !ProfileService.sleeping && root._sysBatName !== ""
        onTriggered: root._reloadPowerFiles()
    }

    Connections {
        target: UPower
        function onOnBatteryChanged(): void { root._schedulePowerRefresh(true); }
    }
    Connections {
        target: ShellState
        function onLockedChanged(): void {
            if (!ShellState.locked)
                root._schedulePowerRefresh(true);
        }
    }
    Connections {
        target: root.battery
        function onStateChanged(): void { root._schedulePowerRefresh(true); }
        function onPercentageChanged(): void { root._schedulePowerRefresh(false); }
    }

    readonly property int batteryHealthPercent: {
        if (batteryPresent && battery?.healthSupported && battery.healthPercentage > 0) {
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
            return "󰚥";
        if (charging)
            return "󱐋";
        if (batteryPercent <= 10)
            return "󰂃";
        const icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(1, Math.min(10, Math.round(batteryPercent / 10)))];
    }

    readonly property string batteryTooltip: {
        if (!batteryPresent)
            return "Battery unavailable";
        const stateWord = pluggedFull ? "AC" : charging ? "Charging" : "Discharging";
        const seconds = charging ? (battery?.timeToFull ?? 0) : discharging ? (battery?.timeToEmpty ?? 0) : 0;
        let result = stateWord + " · " + batteryPercent + "%";
        if (seconds > 0)
            result += "\n" + duration(seconds) + (charging ? " until full" : " remaining");
        if (batteryHealthPercent > 0)
            result += "\nHealth · " + batteryHealthPercent + "%";
        return result;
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
                if (line.includes("(power_supply)")) {
                    root._schedulePowerRefresh(true);
                    return;
                }
                if (!line.includes("change"))
                    return;
                if (line.includes("(backlight)") && root.backlightDevice !== "")
                    brightnessFile.reload();
                else if (line.includes("(leds)") && line.includes("kbd_backlight"))
                    ProfileService.refreshKbdFromSysfs();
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
