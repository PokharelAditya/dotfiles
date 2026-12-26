# Quickshell Island

A low-resource, translucent Cantarell desktop shell for Hyprland with workspaces fixed at the horizontal center of each display. The selected main monitor hosts weather, date/time, media, audio, microphone, ASUS power profile, battery, notifications, and a hover tray drawer, flanked by edge performance bars. Secondary displays show a borderless, tight workspace-only pill. Expanded panels and focus pills stay capped at the main bar's current width. The island and performance bars request compositor blur only inside their rounded outlines.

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
│   └── widgets/               # Shared buttons, HoldButton, hints, slots and scrolling
├── data/                      # cava.conf, emojis.json
└── scripts/                   # Python helpers and the on-demand Wayland frame reader
```

## Complete IPC Command Reference

All commands use the prefix `quickshell ipc call island <command> [args...]`.

### Core Bar, Panels & Displays
| Command | Arguments | Description |
| --- | --- | --- |
| `toggle` | — | Slide the bars in or out |
| `systemTray` | — | Expand the tray for the notification timeout (5 seconds); repeat to collapse |
| `togglePerf` | — | Toggle both edge performance bars |
| `setPerf` | `<true\|false>` | Enable or disable edge performance bars (requires main bar visible) |
| `perf` | — | Toggle the expanded Performance panel |
| `performance` | — | Alias for `perf` |
| `controls` | — | Toggle Control Center (volume, display brightness, tools) |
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
| `launcherTab` | `<apps\|windows\|terminals>` | Open or switch to the requested tab. Repeat the same tab to close (`terminals` maps to `windows`) |
| `power` | — | Toggle the Power menu (Lock / Exit / Hibernate / Reboot / Shutdown) |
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

### Screenshots & Screen Recording
| Command | Arguments | Description |
| --- | --- | --- |
| `ss` | — | Immediately start region selection for a screenshot |
| `screenshot` | — | Immediately capture the focused monitor |
| `screenshotMenu` | — | Open the Capture panel on the Screenshot tab |
| `capture` | — | Toggle the Capture panel from either tab |
| `recordMenu` | — | Open the Capture panel on the Record tab |
| `record` | — | Start recording the focused monitor immediately, or stop and save |
| `toggleRecord` | — | Alias for `record` |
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

- **Global**: Press `Esc` or `q` to close panels. The launcher uses `Esc` or `Ctrl+Q` so `q` can be typed in search.
- **Launcher**: `↓`/`↑` or `Ctrl+J`/`Ctrl+K` select a result. `Enter`, `Ctrl+O`, or left-click opens the app or focuses the window. Right-click a window or press `Ctrl+Shift+Q` to close it. `Tab`/`Shift+Tab` cycle tabs; `Ctrl+H`/`Ctrl+L` move left/right without wrapping. Swipe left for Open Windows, right for All Apps. Vertical gestures scroll the list. `Ctrl+R` (Recent), `Ctrl+A` (A–Z), and `Ctrl+M` (Most Opened) select a persistent app sort order that also applies during search.
- **Power**: Click a button or hold its key for one second: `L` Lock, `E` Exit, `H` Hibernate, `R` Reboot, `S` Shutdown. Release the key early to cancel.
- **Workspaces**: Inactive special workspaces use a faint `workspaceSpecialInactive` tint in Qt `#AARRGGBB` format. Active special workspaces use `tertiary`. Scroll changes one workspace per notch.
- **Clock**: Left-click opens the dual AD/BS Calendar (`h`/`l`, `←`/`→`, mouse wheel, or touchpad swipe switches months with slide animation); right-click opens the Timer & Screen Time panel.
- **Weather**: Left-click opens Weather; scroll (mouse or touchpad) or press `h`/`l` / `←`/`→` to browse hourly forecast times.
- **Media (Bar & Panel)**:
  - Deduplicates `playerctld` and follows `playerctld` MRU order so the most recent player is always shown in the bar and listed first in the panel.
  - Bar: left-click opens Media panel; right/middle-click toggles play/pause; vertical scroll skips prev/next track; horizontal touchpad swipe (`±1%`) or `Shift` + mouse wheel (`±5%`) adjusts that app's PipeWire stream volume.
  - Panel keys: `Tab`/`Shift+Tab` switch player, `Space` play/pause, `j`/`k` next/prev track, `h`/`l` seek `-10s`/`+10s`, `↑`/`↓` per-app volume `+5%`/`-5%`, `s` shuffle, `r` repeat cycle, `e` stop, `q`/`Esc` close. Features a GPU-blurred ambient album backdrop, peeking spinning vinyl deck with animated tonearm, bass-reactive glow, a 25-bar mirrored interactive spectrum waveform seekbar, frosted transport dock, and a track-change sheen transition. All animations pause when hidden or paused, and Cava runs only while playing with a visible visualizer.
- **Sound**: Device-aware speaker/headphone icons with cut mute icons; left-click opens `pavucontrol`, right-click toggles mute. Mouse wheel up/down adjusts `±5%`; touchpad adjusts `±1%` (horizontal left = `-`, right = `+`; vertical up = `+`, down = `-`, opposite of Hyprland natural scroll).
- **ASUS Profile**: Left-click opens `rog-control-center`; right-click cycles profile mode. Press `P` in System Performance to cycle profiles.
- **Battery**: Shows plug (`󰚥`) when full/held on AC (`AC`), lightning bolt (`󱐋`) while charging (`Charging`), and battery level icon + `%` whenever unplugged (`Discharging`), read directly from kernel sysfs (`FileView` + `udevadm`) with battery health in the tooltip. Left-click opens Control Center; right-click opens Power Menu.
- **Notifications**: Left-click the bell to open history; right-click toggles DND. Scroll with the mouse, touchpad or `j`/`k`. Press `d` for DND. Right-click a card to dismiss it. Click **Clear All** or hold `c` for one second to clear history. The `clearNotifications` IPC command remains immediate. On a toast, right-click, `×`, or `dismissToast` marks it read.
- **Control Center**: The header includes a power profile pill and main monitor switcher. The body has volume and brightness sliders plus a 3×3 tools grid. Keyboard backlight changes still show the interactive 36px OSD.
- **Capture Panel**: Click the display name to cycle connected outputs. Screenshot and Record remember separate selections for **Full Display**. For a region or window, select the target first, then the `Instant` / `3s` / `5s` delay starts. An open special workspace takes priority over windows underneath it. Record offers display or region, System audio, Mic, `30/60 FPS`, and `High/High+`. System and Mic mix into one track when both are on. If the system mic is muted, click **Unmute mic** to enable it. The direct `ss`, `screenshot`, `record` and `toggleRecord` commands ignore the panel's countdown and display selections.

## Background work

- Performance pills slide from and back into the main bar. With only the pills visible, the reader samples the bar metrics every four seconds. Opening System Performance requests an immediate detailed sample, then updates every two seconds. The reader stops when neither view needs it, on lock, or during suspend.
- Cava runs only when playing with a visible visualizer. The media artwork animation and marquee pause behind other views. Stopwatch tenths and screen-time charts update only in their respective views.
- Weather reuses fresh results across reloads and defers background refreshes while hidden. Clipboard watchers stay event-driven; the history and thumbnail grid load only when needed.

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
- **Capture**: Physical displays use `gpu-screen-recorder`. `slurp` picks regions and windows. Window shots use Hyprland toplevel export, with a visible-region fallback. Virtual displays use Wayland image copy and FFmpeg (NVENC for video). The first compositor capture builds `scripts/wayland-frames.c` in `$XDG_CACHE_HOME/quickshell/` using `cc`, `wayland-scanner`, `wayland-protocols` and `hyprland-protocols`. Copy-only screenshots use a temporary file removed after `wl-copy` takes ownership.
- **Timers & screen time**: Countdowns use absolute deadlines and survive sleep/reloads/boots; screen time pauses while locked, suspended, or idle for three minutes and records application classes/durations only (never window titles or URLs).
- **Helpers**: `gpu-screen-recorder`, `ffprobe`, `slurp`, `hyprctl`, `jq`, `wl-clipboard` (`wl-copy`/`wl-paste`), `cliphist`, `wtype`, `cava`, `pavucontrol`, `brightnessctl`, `asusctl`, `rog-control-center`, `playerctl`/`playerctld`, Python with PyGObject and python-dbus, and Papirus-Dark icons.
