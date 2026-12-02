hl.config({
	general = {
		layout = "scrolling",
	},

  -- TODO: aspect ratio not working on scrolling but working on dwindle
	layout = {
		single_window_aspect_ratio = { 7, 5 },
		single_window_aspect_ratio_tolerance = 0.12,
	},

	scrolling = {
		fullscreen_on_one_column = true,
		column_width = 0.4975,
    focus_fit_method = 1,
    follow_focus = 1,
    follow_min_visible = 1,
    wrap_focus = false,
    wrap_swapcol = false,
    direction = "right"
	},
})
