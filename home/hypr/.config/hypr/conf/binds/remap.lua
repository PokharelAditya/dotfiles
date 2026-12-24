local remaps = {
	["Metrolist"] = {
    H = { key = "T" },
		[CL .. "H"] = { key = "left", mods = "CTRL" },
		[CL .. "J"] = { key = "down", mods = "CTRL" },
		[CL .. "K"] = { key = "up", mods = "CTRL" },
		[CL .. "L"] = { key = "right", mods = "CTRL" },
		[ALT .. "H"] = { key = "left", mods = "" },
		[ALT .. "J"] = { key = "down", mods = "" },
		[ALT .. "K"] = { key = "up", mods = "" },
		[ALT .. "L"] = { key = "right", mods = "" },
	},
}

local binds = {}

for class, keys in pairs(remaps) do
	binds[class] = {}

	for from, config in pairs(keys) do
		local b = hl.bind(
			from,
			hl.dsp.send_shortcut({
				mods = config.mods or "",
				key = config.key,
			})
		)

		b:set_enabled(false)
		table.insert(binds[class], b)
	end
end

hl.on("window.active", function(w)
	local active = w and w.class

	for class, list in pairs(binds) do
		for _, b in ipairs(list) do
			b:set_enabled(class == active)
		end
	end
end)
