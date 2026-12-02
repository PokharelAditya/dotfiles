---------------------
---- KEYBINDINGS ----
---------------------

hl.config({
  binds = { window_direction_monitor_fallback = false },
})

-- HYPRLAND --
hl.bind(CL .. ALT .. "delete", hl.dsp.exec_cmd("hyprshutdown"))
hl.bind(CL .. ALT .. "R", hl.dsp.exec_cmd("hyprctl reload"))

-- APPS --
hl.bind(MOD .. "T", hl.dsp.exec_cmd(TERM))
hl.bind(MOD .. "B", hl.dsp.exec_cmd(BROWSER))
hl.bind(MOD .. "A", hl.dsp.exec_cmd(MENU))
hl.bind(MOD .. "E", hl.dsp.exec_cmd(FILE))
hl.bind(MOD .. CL .. "B", hl.dsp.exec_cmd(BAR))
hl.bind(MOD .. ALT .. "B", hl.dsp.exec_cmd(ALT_BAR))
hl.bind(MOD .. ALT .. "D", hl.dsp.exec_cmd(VC_OVERLAY))
hl.bind(MOD .. ALT .. "W", hl.dsp.exec_cmd(WALL))

-- WINDOWS --
hl.bind(ALT .. "tab", hl.dsp.focus({ last = true }))
hl.bind(MOD .. "F", hl.dsp.window.fullscreen_state({ action = "toggle", internal = 1, client = 1 }))
hl.bind(MOD .. SH .. "F", hl.dsp.window.fullscreen_state({ action = "toggle", internal = 2, client = 0, layout_aware = false }))
hl.bind(MOD .. ALT .. "F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(MOD .. "Q", hl.dsp.window.close())
hl.bind(MOD .. "mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(MOD .. "mouse:273", hl.dsp.window.resize(), { mouse = true })

-- WORKSPACES --
for i = 1, 10 do
  local key = i % 10
  hl.bind(MOD .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(MOD .. SH .. key, hl.dsp.window.move({ workspace = i }))
  hl.bind(MOD .. CL .. key, function() MoveAllWindowsToWorkspace(i, true) end)
  hl.bind(MOD .. ALT .. key, function() ChangeWorkspace(i) end)
end
hl.bind(MOD .. "W", hl.dsp.workspace.toggle_special("▧"))
hl.bind(MOD .. SH .. "W", hl.dsp.window.move({ workspace = "special:▧" }))
hl.bind(MOD .. CL .. "W", function() MoveAllWindowsToWorkspace("special:▧", true) end)
hl.bind(MOD .. ALT .. "K", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(MOD .. ALT .. "J", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(MOD .. "mouse_up",   hl.dsp.focus({ workspace = "r-1" }))
hl.bind(MOD .. "mouse_down", hl.dsp.focus({ workspace = "r+1" }))

-- SCROLLING LAYOUT --
hl.bind(MOD .. "C", hl.dsp.layout("center"))
hl.bind(MOD .. "H", hl.dsp.layout("focus l"))
hl.bind(MOD .. "L", hl.dsp.layout("focus r"))
hl.bind(MOD .. "K", hl.dsp.layout("focus u"))
hl.bind(MOD .. "J", hl.dsp.layout("focus d"))
hl.bind(MOD .. SH .. "H", hl.dsp.layout("swapcol l"))
hl.bind(MOD .. SH .. "L", hl.dsp.layout("swapcol r"))
hl.bind(MOD .. SH .. "K", hl.dsp.window.move({ direction = "up" }))
hl.bind(MOD .. SH .. "J", hl.dsp.window.move({ direction = "down" }))
hl.bind(MOD .. CL .. "H", hl.dsp.layout("colresize -0.05"), { repeating = true })
hl.bind(MOD .. CL .. "L", hl.dsp.layout("colresize +0.05"), { repeating = true })
hl.bind(MOD .. CL .. "K", hl.dsp.window.resize({ x = 0, y = 25, relative = true }), { repeating = true })
hl.bind(MOD .. CL .. "J", hl.dsp.window.resize({ x = 0, y = -25, relative = true }), { repeating = true })
hl.bind(MOD .. ALT .. "H", hl.dsp.layout("move +100"), { repeating = true })
hl.bind(MOD .. ALT .. "L", hl.dsp.layout("move -100"), { repeating = true })
hl.bind(MOD .. "space", hl.dsp.layout("colresize 0.4975"))
hl.bind(MOD .. "X", hl.dsp.layout("consume"))
hl.bind(MOD .. "V", hl.dsp.layout("expel"))
hl.bind(MOD .. "P", hl.dsp.layout("promote"))

-- MONITOR --
hl.bind(MOD .. "left",  hl.dsp.focus({ monitor = "left" }))
hl.bind(MOD .. "right", hl.dsp.focus({ monitor = "right" }))
hl.bind(MOD .. "up", hl.dsp.focus({ monitor = "up" }))
hl.bind(MOD .. "down", hl.dsp.focus({ monitor = "down" }))
hl.bind(MOD .. SH .. "left", function() WindowToMonitor("left", true) end)
hl.bind(MOD .. SH .. "right", function() WindowToMonitor("right", true) end)
hl.bind(MOD .. SH .. "up", function() WindowToMonitor("up", true) end)
hl.bind(MOD .. SH .. "down", function() WindowToMonitor("down", true) end)
hl.bind(MOD .. CL .. "left", function() MoveAllWindowsToMonitor("left", true) end)
hl.bind(MOD .. CL .. "right", function() MoveAllWindowsToMonitor("right", true) end)
hl.bind(MOD .. CL .. "up", function() MoveAllWindowsToMonitor("up", true) end)
hl.bind(MOD .. CL .. "down", function() MoveAllWindowsToMonitor("down", true) end)
hl.bind(MOD .. ALT .. "left", function() WorkspaceToMonitor("left") end)
hl.bind(MOD .. ALT .. "right", function() WorkspaceToMonitor("right") end)
hl.bind(MOD .. ALT .. "up", function() WorkspaceToMonitor("up") end)
hl.bind(MOD .. ALT .. "down", function() WorkspaceToMonitor("down") end)

-- Laptop multimedia keys -- 
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 10%+"),                         { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 10%-"),                         { locked = true, repeating = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
hl.bind(MOD .. "mouse:276", hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind(MOD .. "mouse:275", hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("~/.config/hypr/scripts/touchpad/toggle.sh"), { locked = true })


-- For controlling androids
-- hl.workspace_rule({
--     workspace       = "special:scrcpyWorkspace",
--     on_created_empty = 'scrcpy --otg --shortcut-mod=lsuper --window-title="specialScrcpy"',
-- })
--
-- -- hl.bind(MOD .. "S", hl.dsp.workspace.toggle_special("scrcpyWorkspace"))
-- -- hl.bind(MOD .. "S", hl.dsp.sendshortcut("ALT_R", "Return"))
-- hl.bind(MOD .. "S", hl.dsp.exec_cmd("hyprctl dispatch togglespecialworkspace scrcpyWorkspace"))
-- hl.bind(MOD .. "S", hl.dsp.submap("scrcpyMode"))
--
-- hl.define_submap("scrcpyMode", function()
--     hl.bind(MOD .. "S", hl.dsp.workspace.toggle_special("scrcpyWorkspace"))
--     hl.bind(MOD .. "S", hl.dsp.submap("reset"))
--     hl.bind(MOD .. "Escape", hl.dsp.submap("reset"))
--
-- end)
--
-- hl.window_rule({
--     name  = "scrcpy-transparent",
--     match = { title = "specialScrcpy" },
--     opacity  = 0,
--     no_blur  = true,
-- })
