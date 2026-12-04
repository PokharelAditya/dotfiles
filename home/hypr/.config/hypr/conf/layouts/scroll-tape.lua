local block_scroll_focus = hl.window_rule({
  name = "keyboard-scroll-no-focus",
  enabled = false,
  match = { float = false },
  no_focus = true,
})

local function focus_visible_window(workspace, monitor, active)
  local mode = monitor.mode
  local left, top = monitor.x, monitor.y
  local right, bottom = left + mode.width, top + mode.height

  local function on_screen(window)
    local position, size = window.at, window.size
    return position.x < right and position.x + size.x > left
      and position.y < bottom and position.y + size.y > top
  end

  if on_screen(active) then
    return
  end

  local candidates = {}
  for _, window in ipairs(workspace:get_windows()) do
    if not window.floating and window.visible and on_screen(window) then
      candidates[#candidates + 1] = window
    end
  end
  if #candidates == 0 or not hl.dispatch(hl.dsp.layout("inhibit_scroll 1")).ok then
    return
  end

  local no_warps
  local ok, err = pcall(function()
    -- Use Hyprland's center-column focus with the tape held in place.
    hl.dispatch(hl.dsp.layout("move 0"))
    local focused = hl.get_active_window()
    if focused and focused.visible and on_screen(focused) then
      return
    end

    -- The center window may have a no_focus rule. Try the other visible windows.
    no_warps = hl.get_config("cursor.no_warps")
    hl.config({ cursor = { no_warps = true } })
    for _, window in ipairs(candidates) do
      hl.dispatch(hl.dsp.focus({ window = window }))
      -- A partly visible window can have its center on the next monitor.
      if hl.get_active_monitor() ~= monitor then
        hl.dispatch(hl.dsp.focus({ monitor = monitor }))
      end
      if window.active then
        break
      end
    end
  end)
  hl.dispatch(hl.dsp.layout("inhibit_scroll 0"))
  if no_warps ~= nil then
    hl.config({ cursor = { no_warps = no_warps } })
  end
  if not ok then
    error(err, 0)
  end
end

function MoveScrollTape(offset)
  local monitor = hl.get_active_monitor()
  local workspace = monitor and (monitor.active_special_workspace or monitor.active_workspace)
  if not workspace or workspace.tiled_layout ~= "scrolling" then
    return
  end

  local active = hl.get_active_window()
  local before = active and active.workspace == workspace and not active.floating and active.at
  local move = hl.dsp.layout("move " .. offset)
  local fit_method = hl.get_config("scrolling.focus_fit_method")

  -- Keep this step independent of focus, including at the start of the tape.
  hl.config({ scrolling = { focus_fit_method = 0 } })
  block_scroll_focus:set_enabled(true)
  local ok, result = pcall(hl.dispatch, move)
  block_scroll_focus:set_enabled(false)
  hl.config({ scrolling = { focus_fit_method = fit_method } })

  if not ok then
    error(result, 0)
  end

  local after = before and active.at
  if result.ok and after and (after.x ~= before.x or after.y ~= before.y) then
    focus_visible_window(workspace, monitor, active)
  end
end
