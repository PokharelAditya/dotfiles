---------------------
---- KEYBINDINGS ----
---------------------

function KEYBINDINGS(m)

  -- HYPRLAND --
  hl.bind(CL .. ALT .. "delete", hl.dsp.exec_cmd("hyprshutdown"))
  hl.bind(CL .. ALT .. "R", hl.dsp.exec_cmd("hyprctl reload"))

  -- QUICKSHELL --
  hl.bind(CL .. ALT .. "R", hl.dsp.exec_cmd(Q_RELOAD))
  hl.bind(m .. CL .. "B", hl.dsp.exec_cmd(Q_BAR))
  hl.bind(m .. ALT .. "B", hl.dsp.exec_cmd(Q_CYCLE_MONITOR))

  hl.bind(m .. SH .. "B", hl.dsp.exec_cmd(Q_PERF_BAR))
  hl.bind(m .. "I", hl.dsp.exec_cmd(Q_PERF_PANEL))

  hl.bind(m .. "A", hl.dsp.exec_cmd(Q_LAUNCHER_APPS))
  hl.bind(m .. SH .. "A", hl.dsp.exec_cmd(Q_LAUNCHER_WINDOWS))

  hl.bind(m .. "N", hl.dsp.exec_cmd(Q_NOTIFICATIONS))
  hl.bind(m .. SH .. "N", hl.dsp.exec_cmd(Q_DISMISS_TOAST))
  hl.bind(m .. ALT .. "N", hl.dsp.exec_cmd(Q_DND_NOTIFICATIONS))

  hl.bind(m .. SH .. "S", hl.dsp.exec_cmd(Q_CAPTURE))
  hl.bind("Print", hl.dsp.exec_cmd(Q_SS))
  hl.bind(m .. "S", hl.dsp.exec_cmd(Q_SS_FULL))
  hl.bind(m .. "R", hl.dsp.exec_cmd(Q_RECORD))

  hl.bind(m .. "T", hl.dsp.exec_cmd(Q_TUNES))

  hl.bind(m .. "V", hl.dsp.exec_cmd(Q_CLIPBOARD))
  hl.bind(m .. ALT .. "V", hl.dsp.exec_cmd(Q_CLIPBOARD_IMAGES))
  hl.bind(m .. "semicolon", hl.dsp.exec_cmd(Q_EMOJIS))

  -- U for system updates, G for, Z for disabling enabling hypridle mode

  hl.bind("XF86Launch4", hl.dsp.exec_cmd(Q_LOCK))
  hl.bind("Scroll_Lock", hl.dsp.exec_cmd(Q_LOCK))
  hl.bind(m .. "X", hl.dsp.exec_cmd(Q_SETTINGS))
  hl.bind(m .. "P", hl.dsp.exec_cmd(Q_POWER))

  -- APPS --
  hl.bind(m .. "return", hl.dsp.exec_cmd(TERM))
  hl.bind(m .. "B", hl.dsp.exec_cmd(BROWSER))
  hl.bind(m .. "E", hl.dsp.exec_cmd(FILE))
  hl.bind(MOD .. "O", hl.dsp.exec_cmd(NOTES))
  hl.bind(m .. ALT .. "E", hl.dsp.exec_cmd(ALT_FILE))
  hl.bind(MOD .. ALT .. "D", hl.dsp.exec_cmd(VC_OVERLAY))
  hl.bind(m .. ALT .. "W", hl.dsp.exec_cmd(WALL))

  -- WINDOWS --
  hl.bind(ALT .. "tab", hl.dsp.focus({ last = true }))
  hl.bind(m .. SH .. "F", hl.dsp.window.fullscreen_state({ action = "toggle", internal = 2, client = 0, layout_aware = false }))
  hl.bind(m .. CL .. "F", hl.dsp.window.fullscreen_state({ action = "toggle", internal = 1, client = 1, layout_aware = false }))
  hl.bind(m .. ALT .. "F", hl.dsp.window.float({ action = "toggle" }))
  hl.bind(m .. "Q", hl.dsp.window.close())
  hl.bind(MOD .. "mouse:272", hl.dsp.window.drag(),   { mouse = true })
  hl.bind(MOD .. "mouse:273", hl.dsp.window.resize(), { mouse = true })

  -- WORKSPACES --
  for i = 1, 10 do
    local key = i % 10
    hl.bind(m .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(m .. SH .. key, hl.dsp.window.move({ workspace = i }))
    hl.bind(m .. CL .. key, function() MoveAllWindowsToWorkspace(i, true) end)
    hl.bind(m .. ALT .. key, function() ChangeWorkspace(i) end)
  end
  hl.bind(m .. "W", hl.dsp.workspace.toggle_special("▧"))
  hl.bind(m .. SH .. "W", hl.dsp.window.move({ workspace = "special:▧" }))
  hl.bind(m .. CL .. "W", function() MoveAllWindowsToWorkspace("special:▧", true) end)
  hl.bind(m .. ALT .. "K", hl.dsp.focus({ workspace = "r-1" }))
  hl.bind(m .. ALT .. "J", hl.dsp.focus({ workspace = "r+1" }))
  hl.bind(m .. "mouse_up",   hl.dsp.focus({ workspace = "r-1" }))
  hl.bind(m .. "mouse_down", hl.dsp.focus({ workspace = "r+1" }))

  -- SCROLLING LAYOUT --
  hl.bind(m .. "space", hl.dsp.layout("fit_into_view"))
  hl.bind(m .. CL .. "space", hl.dsp.layout("fit visible"))
  hl.bind(m .. "R", hl.dsp.layout("colresize 0.5"))
  hl.bind(m .. "F", hl.dsp.layout("fit active"))
  hl.bind(m .. "C", hl.dsp.layout("center"))
  hl.bind(m .. SH .. "X", hl.dsp.layout("consume"))
  hl.bind(m .. SH .. "V", hl.dsp.layout("expel"))
  hl.bind(m .. SH .. "P", hl.dsp.layout("promote"))
  hl.bind(m .. "H", hl.dsp.layout("focus l"))
  hl.bind(m .. "L", hl.dsp.layout("focus r"))
  hl.bind(m .. "K", hl.dsp.layout("focus u"))
  hl.bind(m .. "J", hl.dsp.layout("focus d"))
  hl.bind(m .. SH .. "H", hl.dsp.layout("swapcol l"))
  hl.bind(m .. SH .. "L", hl.dsp.layout("swapcol r"))
  hl.bind(m .. SH .. "K", hl.dsp.window.move({ direction = "up" }))
  hl.bind(m .. SH .. "J", hl.dsp.window.move({ direction = "down" }))
  hl.bind(m .. CL .. "H", hl.dsp.layout("colresize -0.05"), { repeating = true })
  hl.bind(m .. CL .. "L", hl.dsp.layout("colresize +0.05"), { repeating = true })
  hl.bind(m .. CL .. "K", hl.dsp.window.resize({ x = 0, y = 25, relative = true }), { repeating = true })
  hl.bind(m .. CL .. "J", hl.dsp.window.resize({ x = 0, y = -25, relative = true }), { repeating = true })
  hl.bind(m .. ALT .. "H", function() MoveScrollTape(100) end, { repeating = true })
  hl.bind(m .. ALT .. "L", function() MoveScrollTape(-100) end, { repeating = true })
  hl.bind(MOD .. SH .. "mouse_up", hl.dsp.layout("focus l"))
  hl.bind(MOD .. SH .. "mouse_down", hl.dsp.layout("focus r"))

  -- MONITOR --
  hl.bind(m .. "left",  hl.dsp.focus({ monitor = "left" }))
  hl.bind(m .. "right", hl.dsp.focus({ monitor = "right" }))
  hl.bind(m .. "up", hl.dsp.focus({ monitor = "up" }))
  hl.bind(m .. "down", hl.dsp.focus({ monitor = "down" }))
  hl.bind(m .. SH .. "left", function() WindowToMonitor("left", true) end)
  hl.bind(m .. SH .. "right", function() WindowToMonitor("right", true) end)
  hl.bind(m .. SH .. "up", function() WindowToMonitor("up", true) end)
  hl.bind(m .. SH .. "down", function() WindowToMonitor("down", true) end)
  hl.bind(m .. CL .. "left", function() MoveAllWindowsToMonitor("left", true) end)
  hl.bind(m .. CL .. "right", function() MoveAllWindowsToMonitor("right", true) end)
  hl.bind(m .. CL .. "up", function() MoveAllWindowsToMonitor("up", true) end)
  hl.bind(m .. CL .. "down", function() MoveAllWindowsToMonitor("down", true) end)
  hl.bind(m .. ALT .. "left", function() WorkspaceToMonitor("left") end)
  hl.bind(m .. ALT .. "right", function() WorkspaceToMonitor("right") end)
  hl.bind(m .. ALT .. "up", function() WorkspaceToMonitor("up") end)
  hl.bind(m .. ALT .. "down", function() WorkspaceToMonitor("down") end)

  -- Laptop multimedia keys -- 
  hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
  hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
  hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
  hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
  hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 10%+"), { locked = true, repeating = true })
  hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 10%-"), { locked = true, repeating = true })
  hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl --player=playerctld next"), { locked = true })
  hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl --player=playerctld play-pause"), { locked = true })
  hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl --player=playerctld play-pause"), { locked = true })
  hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl --player=playerctld previous"), { locked = true })
  hl.bind(m .. "mouse:276", hl.dsp.exec_cmd("playerctl --player=playerctld next"),       { locked = true })
  hl.bind(m .. "mouse:275", hl.dsp.exec_cmd("playerctl --player=playerctld previous"),   { locked = true })
  hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("~/.config/hypr/scripts/touchpad/toggle.sh"), { locked = true })
end

KEYBINDINGS(MOD)
