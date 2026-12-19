# Dynamic Island Shell (Quickshell 0.3.2)

Self-contained Quickshell setup for Hyprland (Lua mode) with a slim dynamic
island bar, app launcher, notifications + history, power menu, and glass lock screen.

## Layout

- **Laptop display (`eDP-1` / `eDP-2`):**
  - **Center (always screen-centered):** Waybar-inspired widening pill workspaces
    (strictly one active workspace across all monitors; only the focused monitor
    highlights an active workspace).
  - **Left of workspaces:** Clock (12-hour format; expands inline on hover to show
    weekday and date; click opens Notification History) and Battery (discharging:
    level icon + `%`; charging: charging icon only; full/plugged: plug icon only;
    click opens Power Menu).
  - **Right of workspaces:** Sound icon (detects speaker level, muted, headphones,
    headset, bluetooth; expands slider + `%` on volume change or hover), Mic icon
    (on/off only, click toggles mute), Brightness icon (expands slider + `%` on
    change or hover), and Tray toggle icon (expands system tray + quick shell
    actions on hover).
  - The bar hugs its content tightly with no wasted empty space and expands/shrinks
    independently to the left or right while keeping workspaces locked to the exact
    horizontal center of the screen.
- **External displays:** Compact centered workspace-only pill.

## Dynamic Island Modes

- **App Launcher:** Expands top-centered with a search bar at the top and three
  tabs: **All Apps**, **Kitties** (open Kitty terminals), and **Open Apps**
  (all other open windows). Navigate with `Up`/`Down`, switch tabs with `Tab`,
  `Enter` to launch/focus, `Esc` or click outside to close.
- **Notifications & History:** Incoming notifications morph the island into a
  notification banner (pauses countdown on hover, supports actions and dismiss).
  Notification History lists past notifications with DND toggle and Clear All.
  *(Stop `dunst` so Quickshell can claim `org.freedesktop.Notifications`:
  `systemctl --user disable --now dunst.service`.)*
- **Power Menu:** Lock, Logout (`hyprshutdown`), Hibernate, Reboot, Poweroff
  (`Left`/`Right` or `1`–`5`, `Enter`, `Esc`).
- **Glass Lock Screen:** `WlSessionLock` + PAM (`hyprlock` config) translucent
  glass lock screen using Hyprland's `session_lock_xray` + `session_lock_blur`.

## Files

- `Theme.qml`: Single source of truth for all colors, opacities (0.69 matching
  Kitty), and fonts (`Cantarell` for UI, `Symbols Nerd Font` for icons).
- `Settings.qml`: Dimensions, outputs, timings, formats, and commands.
- `ShellState.qml`: Dynamic island mode & lock screen state.
- `Desktop.qml`: Clock, PipeWire audio/mic + device detection, UPower battery,
  and sysfs backlight.
- `Notifications.qml`: Native `NotificationServer` + history store.
- `components/`: `Island.qml`, `Workspaces.qml`, `LeftModules.qml`,
  `RightModules.qml`, `ExpandableSlot.qml`, `Tray.qml`, `TrayMenu.qml`,
  `AppLauncher.qml`, `NotificationToast.qml`, `NotificationHistory.qml`,
  `PowerMenu.qml`, `LockScreen.qml`, `BarButton.qml`, `Hint.qml`.

## IPC Commands

```sh
quickshell ipc call island launcher       # Toggle App Launcher
quickshell ipc call island notifications  # Toggle Notification History
quickshell ipc call island power          # Toggle Power Menu
quickshell ipc call island lock           # Lock screen
quickshell ipc call island close          # Return to bar mode
quickshell ipc call island toggle         # Hide/show bar
quickshell ipc call island reload         # Reload shell
quickshell ipc call island status         # JSON status
```
