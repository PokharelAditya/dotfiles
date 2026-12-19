--------------------
---- DECORATION ----
--------------------

hl.config({
	decoration = {
		active_opacity = 1,
		inactive_opacity = 1,
		fullscreen_opacity = 1,

		rounding = 8,
		rounding_power = 10,

		border_part_of_window = true,

		dim_inactive = true,
		dim_strength = 0.1,
		dim_modal = true,
		dim_special = 0.12,
		dim_around = 0.4,

		blur = {
			enabled = true,
			ignore_opacity = true,
			new_optimizations = true,
			special = false,
			popups = true,
			input_methods = true,
			brightness = 0.88,
			contrast = 1.1,
			vibrancy = 0.15,
			vibrancy_darkness = 1,
			size = 10,
			passes = 2,
			noise = 0.01,
			-- variant = 3 ,
			-- drops = { speed = 5 }
		},

		shadow = {
			enabled = true,
			color = ACTIVE_SHADOW,
			color_inactive = INACTIVE_SHADOW,
			range = 8,
			render_power = 3,
		},

		glow = {
			enabled = false,
		},

		motion_blur = {
			enabled = false,
		},

		wobble = {
			enabled = false,
		},
	},
})

hl.layer_rule({
	name = "quickshell-island-blur",
	match = { namespace = "^quickshell-island$" },
	blur = true,
	blur_popups = true,
	ignore_alpha = 0.05,
})
