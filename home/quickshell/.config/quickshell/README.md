# Quickshell island

A slim, translucent Cantarell shell with workspaces fixed at the horizontal center of each display. The selected main monitor also has weather, date/time, media, audio, microphone, brightness, ASUS profile, battery and a tray drawer. Other monitors show workspaces only. Workspace pills have active and inactive states, without occupancy dots.

Run `quickshell --no-duplicate --daemonize`. The root configuration selects Papirus-Dark icons. Quickshell must already be started by your desktop session for these commands to work; this setup does not edit your compositor's autostart or keybindings.

## Commands

All commands use the prefix `quickshell ipc call island`. Examples:

```sh
quickshell ipc call island toggle                 # Slide the bars in/out
quickshell ipc call island togglePerf             # Toggle both edge performance bars
quickshell ipc call island setPerf true           # Requires the main bar to be on
quickshell ipc call island setMonitor eDP-2        # Most recently chosen monitor wins
quickshell ipc call island cycleMonitor
quickshell ipc call island monitors               # Connected monitors + saved priority
quickshell ipc call island launcher
quickshell ipc call island launcherTab terminals  # apps / terminals / windows
quickshell ipc call island power
quickshell ipc call island lock
quickshell ipc call island close
quickshell ipc call island status
quickshell ipc call island reload
```

Monitor preferences follow the last-set order. Disconnecting the preferred display chooses the next connected display in that order; reconnecting it restores its priority. Both performance islands follow the main monitor. Their available width tracks the central capsule, falling back to CPU/GPU temperatures on the left and memory percentage on the right. If even those cannot fit, an edge island hides until space returns. Telemetry runs every two seconds only while the performance islands are enabled and the bar is visible/unlocked. Suspended or inaccessible NVIDIA GPUs are omitted; the script checks runtime power state before accessing NVML. It also omits the GPU fan when the dGPU is unavailable.

## Notifications

```sh
quickshell ipc call island notifications
quickshell ipc call island dismissToast           # Hide current toast; keep it in history
quickshell ipc call island clearToast             # Alias for dismissToast
quickshell ipc call island dnd                    # Toggle persistent Do Not Disturb
quickshell ipc call island setDnd true
quickshell ipc call island clearNotifications     # Explicitly delete history
quickshell ipc call island dismissNotification 12 # Remove one history UID
```

Notification toasts and expanded panels use the overlay layer so they appear above fullscreen applications. Dismissing a toast preserves its history entry. History has no age-based or small count-based eviction; it remains until cleared. Actions belonging to an application from an earlier shell session cannot be invoked after that session has ended. The shell's native NotificationServer must own `org.freedesktop.Notifications`; another notification daemon such as Dunst must not be running at the same time.

## Screenshots and recording

```sh
quickshell ipc call island screenshot             # Capture focused monitor immediately
quickshell ipc call island screenshotMenu         # Region / window / monitor options
quickshell ipc call island record                 # Open the recording tab
quickshell ipc call island toggleRecord           # Start monitor recording / stop & save
quickshell ipc call island setScreenshotOptions true false  # Save yes, clipboard no
```

Both screenshots and recordings use the installed gpu-screen-recorder backend. Region/window selection uses slurp and Hyprland's visible-window geometry. The Save and Copy switches apply to both the immediate screenshot command and the capture panel; the last enabled destination cannot be switched off. Screenshots save as `~/Pictures/screenshot-date-time.png` with a fractional-second suffix to avoid collisions. Copy-only temporary images are removed after wl-copy takes ownership. Recordings save as MP4 files under `~/Videos`; click the red recording indicator or run `toggleRecord` to finalize and save. System sound, microphone, FPS and quality controls are in the recording tab. Stopping targets only this shell's recorder process.

Capture support depends on gpu-screen-recorder and the output. Virtual/headless outputs may not be capturable by the KMS backend; failures are reported in notifications. No streaming or replay buffers are configured.

## Clipboard and emojis

```sh
quickshell ipc call island clipboard
quickshell ipc call island clipboardTab images
quickshell ipc call island emojis
```

Two managed wl-paste watchers collect text and images through cliphist. They start with Quickshell and are replaced on configuration reload. The shell uses its own persistent database; an existing default cliphist database is imported once when first initialized. Copied items marked sensitive by the Wayland clipboard source are skipped. The shell's database uses a very high item limit so ordinary history is not evicted at cliphist's default 750-item limit.

Click a text/image entry to restore it to the clipboard, then paste normally. Individual entries and the full history can be cleared in the panel. Image thumbnails are generated only for instantiated image cells.

The emoji tab has a searchable, bundled catalog and persistent recents. Multi-paste releases the shell's keyboard grab and types directly into the focused application with wtype, keeping the picker open for repeated clicks. Search temporarily acquires keyboard focus; choosing an emoji releases it before typing. Auto-close closes the picker after an insertion. Use the close button when Multi-paste is active, since Escape belongs to the target application while the shell releases keyboard focus. Recent emoji history clears independently of clipboard history.

## Media, weather, calendar and calculator

```sh
quickshell ipc call island media
quickshell ipc call island toggleVisualizer       # Persistent setting; stops Cava when off
quickshell ipc call island setVisualizer false
quickshell ipc call island calendar
quickshell ipc call island weather
quickshell ipc call island calculator
quickshell ipc call island cycleProfile
```

Media players are discovered and controlled through native MPRIS signals. While playing, album art spins beside an eight-band Cava visualizer, or a scrolling title if the visualizer is disabled. Cava stops when paused, disabled, locked, or the bars are hidden. A track/source change sends a brief accent sweep across the main island. Click the media area to choose a player and use its controls; middle/right click toggles playback, and scrolling skips tracks. The date expands by default when media is paused and collapses when the media banner is visible; hover still reveals it.

Click the clock for the dual Gregorian/Bikram Sambat calendar. Each cell shows both dates. Nepali month data covers BS 2070–2095 and was checked against [nepali-datetime's month table](https://github.com/amitgaru2/nepali-datetime/blob/master/nepali_datetime/data/calendar_bs.csv); dates outside that range show a dash instead of an invented conversion.

Weather uses Open-Meteo, a local cache, and a 30-minute refresh. Kathmandu is the initial location; use the pencil button to choose your city. No IP-based location service is used. The bar's weather icon opens current conditions and hourly/daily forecasts.

The calculator preserves its expression, last answer and history. It supports parentheses, arithmetic, `%` as remainder, powers, `pi`, `e`, `ans`, and `sqrt`, `abs`, `sin`, `cos`, `tan`, `log` (base 10), `ln`, `round`, `floor`, `ceil`. Trigonometric functions use radians. Enter evaluates; click a history row to copy its result, or right-click to restore its expression. Expressions are parsed without JavaScript eval.

The power-profile icon uses asusd's D-Bus signals and `NextPlatformProfile`, without polling `asusctl`. Battery is immediately to its right and opens the power menu.

## Timer, stopwatch and screen time

```sh
quickshell ipc call island timer
quickshell ipc call island startTimer 300
quickshell ipc call island pauseTimer
quickshell ipc call island screentime
quickshell ipc call island clearScreenTime         # Explicitly erase app-usage history
```

Countdowns use absolute deadlines and resume across sleep, shell reloads and boots. The stopwatch preserves elapsed time, running state and laps; its 100 ms display timer runs only while the panel is visible. Timer completion creates a notification.

Screen time measures focused-application time from Hyprland events. It pauses while locked, suspended, or idle for three minutes; media/compositor idle inhibitors are respected. A 60-second checkpoint updates long sessions, and daily boundaries are split correctly. The screen-time tab shows today's usage, rolling 7/30-day totals and daily averages, a week chart, and per-app breakdowns for Today / 7 days / 30 days. Averages include all days in the displayed period. Application classes and durations are stored; window titles and browsing URLs are not recorded. History has no automatic age cutoff.

## Theme, configuration and private data

The live palette is [colors.json](./colors.json); [Theme.qml](./Theme.qml) defines semantic surfaces, opacity and typography. [Settings.qml](./Settings.qml) contains dimensions, timings and default commands. Other UI components use these tokens.

The Matugen template is [quickshell.json](../skwd-wall-v2/matugen/custom/quickshell.json). Configure your third-party theme app to render that template to `~/.config/quickshell/colors.json`. The palette reloads automatically. The third-party application's configuration is not edited here.

Configuration and helper scripts are under `~/.config/quickshell` for backup. Runtime/preferences and private histories are stored outside that directory:

| Data | Location |
| --- | --- |
| Preferences, emoji recents, calculator state/history | `$XDG_STATE_HOME/quickshell/state.json` |
| Notification history | `$XDG_STATE_HOME/quickshell/notifications.json` |
| Clipboard database | `$XDG_STATE_HOME/quickshell/clipboard.db` |
| Per-app usage history | `$XDG_STATE_HOME/quickshell/screentime.json` |
| Countdown/stopwatch state | `$XDG_STATE_HOME/quickshell/timers.json` |
| Disposable thumbnails and weather cache | `$XDG_CACHE_HOME/quickshell/` |
| Screenshots / recordings | `~/Pictures/` / `~/Videos/` |

State/cache homes default to `~/.local/state` and `~/.cache`. The shell's state directory is private to your user. These runtime files are created by the shell; they are not desktop configuration edits.

All required helper programs were already installed on this machine: gpu-screen-recorder, ffprobe, slurp, hyprctl, jq, wl-clipboard, cliphist, wtype, cava, Python with PyGObject and python-dbus, and Papirus-Dark. NVIDIA telemetry uses the installed NVML library. The installed Quickshell build currently warns that it was built against Qt 6.12.0 while Qt 6.12.1 is installed; update/rebuild Quickshell against the installed Qt version to resolve that binary mismatch.
