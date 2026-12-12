-- For controlling androids
hl.on("workspace.created", function(ws)
  local short = ws.name:match("^special:(.+)$")
	if short=="󰄜" and ws.is_empty then
		hl.exec_cmd('scrcpy --otg --shortcut-mod=ralt --window-title="󰄜"')
	end
end)

hl.window_rule({
  name  = "scrcpy-transparent",
  match = { title = "󰄜" },
  opacity  = 0,
  no_blur  = true,
  fullscreen_state = 1
})

hl.bind(MOD .. ALT .. "S", function()
  hl.dispatch(hl.dsp.workspace.toggle_special("󰄜"))
  hl.dispatch(hl.dsp.submap("scrcpyMode"))
end)

hl.define_submap("scrcpyMode", function()
  hl.bind(MOD .. ALT .. "S", function()
    hl.dispatch(hl.dsp.workspace.toggle_special("󰄜"))
    hl.dispatch(hl.dsp.submap("reset"))
  end)
  hl.bind(MOD .. ALT .. "Q", function()
    hl.dispatch(hl.dsp.exec_cmd("killall scrcpy"))
    hl.dispatch(hl.dsp.submap("reset"))
  end)
  hl.bind(MOD .. ALT .. "Escape", hl.dsp.submap("reset"))
end)

hl.bind(MOD .. ALT .. "Q", function()
  hl.dispatch(hl.dsp.exec_cmd("killall scrcpy"))
  hl.dispatch(hl.dsp.submap("reset"))
end)
