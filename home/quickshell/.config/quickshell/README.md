# Island · version 1

A self-contained Quickshell 0.3.2 bar for Hyprland. No Caelestia installation,
plugins, downloaded fonts, or generated theme integration is required.

- **eDP-1 / eDP-2:** clock, battery, backlight, output volume and microphone on
  the left; workspaces at the exact screen centre; system tray on their right.
- **Other outputs:** a compact workspace-only island, including new monitors.
- Workspaces are local to their monitor, sorted numerically, followed by special
  workspaces with their original icon/name. Only existing workspaces are shown,
  matching `configLaptop` and `modules.json` (`persistent-workspaces: {"*": 0}`).
- 69% translucent capsule using the current Kitty olive palette, with a subtle
  border, animated active indicator, occupancy marks, urgent states and tooltips.
- Tray menus, submenus and tooltips use the same local palette. App-provided tray
  artwork retains its original colours.

## Run

```sh
quickshell --no-duplicate --daemonize
```

For a manual session switch, stop the running Waybar with `pkill -x waybar`, then
run the command above. This configuration never kills another bar automatically.

Hyprland autostart and bar keybindings have **not** been edited, so the current
login setup still starts Waybar. To switch back in this session:

```sh
quickshell kill --path ~/.config/quickshell
waybar -s ~/.config/waybar/themes/ml4w/black/style.css -c ~/.config/waybar/themes/ml4w/configLaptop
```

## Configure

- `Theme.qml`: every shell colour and opacity, plus font families. All other QML
  components refer to these roles. Edit this file for future theming; it is not
  overwritten by Matugen. Initial values were read from Kitty, not linked to it.
- `Settings.qml`: outputs, module visibility, dimensions, clock format, scroll
  increments and mixer command. Set animation durations to `0` to disable motion.
- `components/`: independent layout, workspace, status, tray and popup components.
- `Desktop.qml`: minute clock, native PipeWire / UPower bindings, and backlight.

Changes reload automatically. Blur is requested through Quickshell's background
effect protocol; compositor support determines whether it is applied. Alpha
transparency works independently, without editing Hyprland layer rules.

## Controls

| Area | Action |
| --- | --- |
| Workspace | Click to focus; special workspace click toggles it |
| Workspace | Scroll up: `r-1`; scroll down: `r+1`, on that monitor |
| Clock | Click to switch time/date; hover for the full date |
| Brightness | Scroll ±5%, minimum one hardware brightness unit |
| Output audio | Scroll ±1%, capped at 100%; click opens pavucontrol |
| Output audio | Right or middle click toggles output mute |
| Microphone | Click toggles microphone mute |
| Tray | Left: activate; right: menu; middle: secondary action; scroll forwarded |
| Tray menu | Click submenu to enter; back header or Left to return |
| Tray menu | Up/Down to select, Enter to activate, Escape closes |

The clock's old Waybar action referred to an unavailable Flatpak calendar, so v1
uses an inline date toggle. At narrow laptop resolutions brightness and volume
percentages collapse to icons; their values remain available in tooltips. The
tray can scroll horizontally if it exceeds the available space.

IPC commands, available for future keybindings without changing any now:

```sh
quickshell ipc --path ~/.config/quickshell call island toggle
quickshell ipc --path ~/.config/quickshell call island reload
quickshell ipc --path ~/.config/quickshell call island status
```

## References

Written for this setup, using these projects as implementation references:

- [Caelestia bar](https://github.com/caelestia-dots/shell/tree/main/modules/bar):
  modular structure, reactive per-monitor workspace models, animated active
  selection, and filtering passive tray items.
- [Caelestia workspaces](https://github.com/caelestia-dots/shell/tree/main/modules/bar/components/workspaces):
  monitor-local state and distinct handling of special workspaces.
- [Quickshell 0.3.2 documentation](https://quickshell.org/docs/v0.3.2/):
  layer surfaces, pointer masks, PipeWire tracking, UPower, and DBus menus.

No upstream shell code or assets are vendored. Notifications, launchers, locking,
wallpapers and other services remain handled by the existing desktop applications.
