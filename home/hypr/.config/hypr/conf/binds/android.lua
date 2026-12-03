-- For controlling androids
hl.workspace_rule({
    workspace       = "special:scrcpyWorkspace",
    on_created_empty = 'scrcpy --otg --shortcut-mod=lsuper --window-title="specialScrcpy"',
})

hl.bind(MOD .. "S", hl.dsp.workspace.toggle_special("scrcpyWorkspace"))
-- hl.bind(MOD .. "S", hl.dsp.sendshortcut("ALT_R", "Return"))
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
