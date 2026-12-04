hl.config({
	general = {
		layout = "scrolling",
	},

	scrolling = {
		fullscreen_on_one_column = true,
		column_width = 0.5,
    focus_fit_method = 1,
    follow_focus = 1,
    follow_min_visible = 1,
    wrap_focus = false,
    wrap_swapcol = false,
    direction = "right"
	},
})

require("conf.layouts.scroll-tape")
