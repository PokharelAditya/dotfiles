-----------------
----  EXTRA  ----
-----------------

-- Move all windows to a workspace --
function MoveAllWindowsToWorkspace(ws, f)
  local cws = hl.get_active_special_workspace() or hl.get_active_workspace()
  local windows = hl.get_windows({ workspace = cws })

  for _,w in pairs(windows) do
    hl.dispatch(
      hl.dsp.window.move({
        window = w ,
        workspace = ws ,
        follow = f
      })
    )
  end
end

-- Change the workspace itself --
function ChangeWorkspace(ws)
  local cws = hl.get_active_special_workspace() or hl.get_active_workspace()

  hl.dispatch(
    hl.dsp.workspace.change_id({
      workspace = cws,
      id = ws
    })
  )
end

-- Move a window to a monitor --
function WindowToMonitor(m, f)
  if hl.get_monitor(m) then
    hl.dispatch(
      hl.dsp.window.move({
        monitor = m,
        follow = f
      })
    )
  end
end

-- Move all windows to a monitor --
function MoveAllWindowsToMonitor(m, f)
  if hl.get_monitor(m) then
    local cws = hl.get_active_special_workspace() or hl.get_active_workspace()
    local windows = hl.get_windows({ workspace = cws })

    for _,w in pairs(windows) do
      hl.dispatch(
        hl.dsp.window.move({
          window = w ,
          monitor = m ,
          follow = false
        })
      )
    end

    if f then
      hl.dispatch(
        hl.dsp.focus({
          monitor = m
        })
      )
    end
  end
end

-- Workspace to Monitor --
function WorkspaceToMonitor(m)
  if hl.get_monitor(m) then
    hl.dispatch(
      hl.dsp.workspace.move({
        monitor = m
      })
    )
  end
end

-- Special Dedicated Workspaces --
local specialWorkspaces = {
	["󰍛"] = {
		app = "kitty btop",
		monitors = {
			{ name = "lenovoMonitor", full = 1 },
			{ name = "huaweiTab", full = 2 },
		},
		key = "Escape",
	},
	["♬"] = {
		app = "pear-desktop",
		monitors = {
			{ name = "huaweiTab", full = 2 },
			{ name = "lenovoMonitor", full = 1 },
		},
		key = "M",
	},
	["◉"] = {
		app = "discord",
		monitors = {
			{ name = "lenovoMonitor", full = 1 },
			{ name = "huaweiTab", full = 2 },
		},
		key = "D",
	},
}

hl.on("workspace.created", function(ws)
  local short = ws.name:match("^special:(.+)$")
	local pro = specialWorkspaces[short]
	if pro and ws.is_empty then
		hl.exec_cmd(pro.app)
	end
end)

for name, pro in pairs(specialWorkspaces) do
	local ws = "special:" .. name

	hl.bind(MOD .. pro.key, function()
		local w = hl.get_active_window()
		local focused = w ~= nil and w.workspace ~= nil and w.workspace.name == ws

		if focused then
			hl.dispatch(hl.dsp.workspace.toggle_special(name))
		else
			local active = {}
			local visible = false
			for _, m in ipairs(hl.get_monitors()) do
				local sp = m.active_special_workspace
				if sp and sp.name == ws then
					visible = true
				end
				active[m.name] = true
			end

			local monitor = nil
			local full = 1
			for _, entry in ipairs(pro.monitors) do
				if active[entry.name] then
					monitor = entry.name
					full = entry.full
					break
				end
			end

			hl.window_rule({
				name = "fs-" .. name,
				match = { workspace = "special:" .. name },
				fullscreen_state = full,
			})

			if visible then
				if monitor then
					hl.dispatch(hl.dsp.focus({ monitor = monitor }))
				end
			else
				if monitor then
					hl.dispatch(hl.dsp.focus({ monitor = monitor }))
				end
				hl.dispatch(hl.dsp.workspace.toggle_special(name))
			end
		end
	end)
end
