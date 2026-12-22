# Quickshell Island

A low-resource, translucent Cantarell desktop shell for Hyprland with workspaces fixed at the horizontal center of each display. The selected main monitor hosts weather, date/time, media, audio, microphone, ASUS power profile, battery, notifications, and a hover tray drawer, flanked by edge performance bars. Secondary displays show a borderless, tight workspace-only pill. Every expanded panel and focus pill stays capped at the main bar's current width and can be closed with `Esc` or `q`.

Run `quickshell --no-duplicate --daemonize`. The root configuration selects Papirus-Dark icons and suppresses reload popups (`Quickshell.inhibitReloadPopup()`).

## File Layout

```text
~/.config/quickshell/
├── shell.qml                  # Root shell entry point
├── qmldir                     # Singleton registry
├── conf/                      # User-editable configuration (live-reloaded)
│   ├── colors.json            # Palette tokens consumed by core/Theme.qml
│   └── keybinds.json          # Panel keys, bar mouse/wheel actions, scroll/swipe tuning
├── core/                      # Services, state, theme, settings, keybind helpers
├── ui/
│   ├── LockScreen.qml
│   ├── bar/                   # Island, bar modules, workspaces, tray, perf bars, toast
│   ├── panels/                # Launcher, media, calendar, weather, controls, capture, etc.
│   └── widgets/               # Shared BarButton, Hint, ExpandableSlot, TouchpadScrollBoost
├── data/                      # cava.conf, emojis.json
└── scripts/                   # Python helpers (capture, clipboard, mpris-order, perf, asusd)
```

## Complete IPC Command Reference

All commands use the prefix `quickshell ipc call island <command> [args...]`.

### Core Bar, Panels & Displays
| Command | Arguments | Description |
| --- | --- | --- |
| `toggle` | — | Slide the bars in or out |
| `togglePerf` | — | Toggle both edge performance bars |
| `setPerf` | `<true\|false>` | Enable or disable edge performance bars (requires main bar visible) |
| `perf` | — | Toggle the expanded Performance panel |
| `performance` | — | Alias for `perf` |
| `controls` | — | Toggle the Control Center panel (volume, display & keyboard brightness, tools) |
| `controlCenter` | — | Alias for `controls` |
| `settings` | — | Alias for `controls` |
| `close` | — | Close any open modal panel |
| `reload` | — | Silently reload Quickshell configuration |
| `setMonitor` | `<output>` | Promote output (e.g. `eDP-2`) to top of persistent main-monitor priority |
| `cycleMonitor` | — | Cycle main bar to the next connected monitor and persist priority |
| `monitors` | — | Print JSON with current main monitor, connected outputs, and saved priority |
| `status` | — | Print full JSON diagnostics for bars, media, notifications, audio, battery, and telemetry |

### Launcher, Session & Power
| Command | Arguments | Description |
| --- | --- | --- |
| `launcher` | — | Toggle the App & Window Launcher |
| `launcherTab` | `<apps\|windows\|terminals>` | Open Launcher directly on the given tab (`terminals` maps to `windows`) |
| `power` | — | Toggle the Power menu (Lock / Logout / Hibernate / Reboot / Poweroff) |
| `lock` | — | Activate the PAM-backed Lock Screen |

### Notifications & Do Not Disturb
| Command | Arguments | Description |
| --- | --- | --- |
| `notifications` | — | Toggle the Notification History panel (marks all notifications read) |
| `dismissToast` | — | Dismiss the active notification toast pill and mark it as read |
| `clearToast` | — | Alias for `dismissToast` |
| `dnd` | — | Toggle persistent Do Not Disturb (returns `on` or `off`) |
| `setDnd` | `<true\|false>` | Explicitly enable or disable Do Not Disturb |
| `clearNotifications` | — | Clear all saved notification history |
| `dismissNotification` | `<uid>` | Remove a single notification entry by UID |

### Screenshots & Screen Recording (`gpu-screen-recorder`)
| Command | Arguments | Description |
| --- | --- | --- |
| `screenshot` | — | Immediately capture the focused monitor |
| `screenshotMenu` | — | Open the Capture panel on the Screenshot tab |
| `capture` | — | Alias for `screenshotMenu` |
| `record` | — | Open the Capture panel on the Record tab |
| `toggleRecord` | — | Start monitor recording or stop & save the active recording |
| `setScreenshotOptions` | `<save:bool> <copy:bool>` | Configure Save (`~/Pictures`) and Copy (clipboard); at least one must remain `true` |

### Clipboard & Emojis
| Command | Arguments | Description |
| --- | --- | --- |
| `clipboard` | — | Open Clipboard panel on the Text tab |
| `clipboardTab` | `<text\|images\|emojis>` | Open Clipboard panel on a specific tab |
| `emojis` | — | Open Clipboard panel on the Emojis tab |

### Media, Weather, Calendar, Calculator & Timers
| Command | Arguments | Description |
| --- | --- | --- |
| `media` | — | Toggle the Media panel (MPRIS players sorted most-recent-first + per-app PipeWire volume) |
| `toggleVisualizer` | — | Toggle Cava visualizer vs scrolling title banner (returns `on` or `off`) |
| `setVisualizer` | `<true\|false>` | Explicitly enable or disable the Cava visualizer |
| `weather` | — | Toggle the Weather panel |
| `calendar` | — | Toggle the dual Gregorian (AD) + Nepali (BS) Calendar panel |
| `calculator` | — | Toggle the Calculator panel |
| `timer` | — | Open the Timer / Stopwatch tab |
| `screentime` | — | Open the Screen Time analytics tab |
| `startTimer` | `<seconds>` | Set timer preset in seconds and start/toggle countdown |
| `pauseTimer` | — | Pause an actively running countdown timer |
| `clearScreenTime` | — | Erase all saved screen-time usage history |

### ASUS Power Profile & Keyboard Backlight (`asusd`)
| Command | Arguments | Description |
| --- | --- | --- |
| `cycleProfile` | — | Cycle ASUS platform profile (Quiet / Balanced / Performance) via `asusd` D-Bus |
| `kbdBacklight` | — | Return current keyboard backlight level (`0`–`3`) |
| `setKbdBacklight` | `<0..3>` | Set keyboard backlight level (`0`=Off, `1`=Low, `2`=Med, `3`=High) |
| `cycleKbdBacklight` | — | Cycle keyboard backlight level (`0 -> 1 -> 2 -> 3 -> 0`) |

## Bar Interactions & Shortcuts

- **Global**: Press `Esc` or `q` (when not typing in a search/text field) to close any open panel.
- **Workspaces**: Normal and special workspaces use distinct active/inactive colors. Scroll changes one workspace per notch.
- **Clock**: Left-click opens the dual AD/BS Calendar (`h`/`l`, `←`/`→`, mouse wheel, or touchpad swipe switches months with slide animation); right-click opens the Timer & Screen Time panel.
- **Weather**: Left-click opens Weather; scroll (mouse or touchpad) or press `h`/`l` / `←`/`→` to browse hourly forecast times.
- **Media (Bar & Panel)**:
  - Deduplicates `playerctld` and follows `playerctld` MRU order so the most recent player is always shown in the bar and listed first in the panel.
  - Bar: left-click opens Media panel; right/middle-click toggles play/pause; vertical scroll skips prev/next track; horizontal touchpad swipe (`±1%`) or `Shift` + mouse wheel (`±5%`) adjusts that app's PipeWire stream volume.
  - Panel keys: `Tab`/`Shift+Tab` switch player, `Space` play/pause, `j`/`k` next/prev track, `h`/`l` seek `-10s`/`+10s`, `↑`/`↓` per-app volume `+5%`/`-5%`, `s` shuffle, `r` repeat cycle, `e` stop, `q`/`Esc` close.
- **Sound**: Device-aware speaker/headphone icons with cut mute icons; left-click opens `pavucontrol`, right-click toggles mute. Mouse wheel up/down adjusts `±5%`; touchpad adjusts `±1%` (horizontal left = `-`, right = `+`; vertical up = `+`, down = `-`, opposite of Hyprland natural scroll).
- **ASUS Profile**: Left-click opens `rog-control-center`; right-click cycles profile mode.
- **Battery**: Shows plug (``) at `100%` on AC (`AC`), lightning bolt (`󱐋`) while charging `<100%` (`Charging`), and level icon + `%` when unplugged (`Discharging`), with accurate battery health in the tooltip. Left-click opens Control Center; right-click opens Power Menu.
- **Notifications**: Bell icon sits between the divider and system tray; left-click opens Notifications, right-click toggles DND. Notification toasts stay strictly `36px` tall, animate smoothly when replaced, and mark the notification read on manual dismissal (right-click, `×`, or `dismissToast`).
- **Control Center**: Header includes a live ASUS Power Profile quick-pill (left-click cycles Quiet / Balanced / Performance, right-click opens `rog-control-center`) and a monitor switcher when multiple displays are connected. Body includes large horizontal sliders for Volume, Display Brightness, and ASUS Keyboard Backlight (with event-driven 36px focus pills for all three), plus the 3×3 tools grid. Mouse wheel adjusts volume `±5%` and brightness `±10%`; touchpad scroll adjusts volume/brightness `±1%` with the same directions as the bar controls. Every slider, button, monitor switcher, DND toggle, and tool tile is clickable and stays capped to the bar's current width.
- **Capture Panel**: Screenshot tab offers Region / Window / Active Monitor capture, Save/Copy toggles, and an `Instant` / `3s delay` / `5s delay` timer chip for delayed screenshots. Record tab offers Monitor / Region recording, System audio, Mic, `30/60 FPS`, and `High/High+` quality toggles. All controls stay capped to the bar's current width.

## Theme, Configuration & Private Data

User-editable files live in [`conf/`](./conf/):

- [`conf/colors.json`](./conf/colors.json) — palette tokens live-reloaded by [`core/Theme.qml`](./core/Theme.qml); `core/Theme.qml` also defines semantic surfaces, opacity, and typography.
- [`conf/keybinds.json`](./conf/keybinds.json) — all panel keybindings, bar module mouse/wheel actions, and scroll/swipe tuning. Loaded live by [`core/Keybinds.qml`](./core/Keybinds.qml); omitted keys/actions fall back to defaults, and any binding can be disabled with `null`, `""`, or `"none"`. Key combos use names like `"Escape"`, `"q"`, `"Shift+Tab"`, `"Ctrl+Alt+K"`, `"Left"`, `"F1"`, or arrays of alternatives.
- [`core/Settings.qml`](./core/Settings.qml) contains dimensions, timings, and default commands.

Runtime/preferences and private histories are stored outside `~/.config/quickshell`:

| Data | Location |
| --- | --- |
| Preferences, emoji recents, calculator state/history | `$XDG_STATE_HOME/quickshell/state.json` |
| Notification history | `$XDG_STATE_HOME/quickshell/notifications.json` |
| Clipboard database | `$XDG_STATE_HOME/quickshell/clipboard.db` |
| Per-app usage history | `$XDG_STATE_HOME/quickshell/screentime.json` |
| Countdown/stopwatch state | `$XDG_STATE_HOME/quickshell/timers.json` |
| Disposable thumbnails and weather cache | `$XDG_CACHE_HOME/quickshell/` |
| Screenshots / recordings | `~/Pictures/` / `~/Videos/` |

## Additional Notes

- **Matugen**: The template is [`../skwd-wall-v2/matugen/custom/quickshell.json`](../skwd-wall-v2/matugen/custom/quickshell.json) (palette keys match `core/Theme.qml`; its output path and reload command are commented out in the template). Render it to `~/.config/quickshell/conf/colors.json`; `core/Theme.qml` watches the file, tolerates JSONC comments, and reloads the palette automatically.
- **Notifications**: The native `NotificationServer` must own `org.freedesktop.Notifications` (do not run Dunst alongside it). History has no automatic age/count eviction; manual dismissal marks only that toast as read, while opening the Notifications panel marks all read.
- **Clipboard & emojis**: Managed `wl-paste --watch` collectors store text/images via `cliphist` in `$XDG_STATE_HOME/quickshell/clipboard.db`; copied items marked sensitive are skipped. Multi-paste emojis use `wtype` into the focused window.
- **Capture**: Screenshots and recordings use `gpu-screen-recorder`; region/window selection uses `slurp` and Hyprland geometry. Copy-only screenshots use a temporary file removed after `wl-copy` takes ownership.
- **Timers & screen time**: Countdowns use absolute deadlines and survive sleep/reloads/boots; screen time pauses while locked, suspended, or idle for three minutes and records application classes/durations only (never window titles or URLs).
- **Helpers**: `gpu-screen-recorder`, `ffprobe`, `slurp`, `hyprctl`, `jq`, `wl-clipboard` (`wl-copy`/`wl-paste`), `cliphist`, `wtype`, `cava`, `pavucontrol`, `brightnessctl`, `asusctl`, `rog-control-center`, `playerctl`/`playerctld`, Python with PyGObject and python-dbus, and Papirus-Dark icons.
