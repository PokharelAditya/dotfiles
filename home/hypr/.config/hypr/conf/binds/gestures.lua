hl.config({
	gestures = {
    workspace_swipe_cancel_ratio= 0.32,
    workspace_swipe_direction_lock = false,
    workspace_swipe_distance = 250,
    workspace_swipe_forever = true,
    workspace_swipe_touch = true,
    workspace_swipe_use_r = true,

    scrolling = {
      move_snap_to_grid = false,
      move_snap_cursor = true
    },
	},
})

hl.gesture({ fingers = 2, direction = "pinch", mods = MOD, action = "cursor_zoom", zoom_level = 1.2, mode = "live" })
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move", scale = 2 })
hl.gesture({ fingers = 3, direction = "swipe", mods = MOD, action = "resize" })
hl.gesture({
	fingers = 4,
	direction = "left",
	action = function()
		hl.exec_cmd("playerctl --player=playerctld pause")
	end,
})
hl.gesture({
	fingers = 4,
	direction = "right",
	action = function()
		hl.exec_cmd("playerctl --player=playerctld play")
	end,
})
hl.gesture({
	fingers = 4,
	direction = "left",
	mods = MOD,
	action = function()
		hl.exec_cmd("playerctl --player=playerctld previous")
	end,
})
hl.gesture({
	fingers = 4,
	direction = "right",
	mods = MOD,
	action = function()
		hl.exec_cmd("playerctl --player=playerctld next")
	end,
})
