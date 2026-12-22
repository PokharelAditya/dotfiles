local remaps = {
    ["Metrolist"] = { M = "T" },
}

local binds = {}

for class, keys in pairs(remaps) do
    binds[class] = {}
    for from, to in pairs(keys) do
        local b = hl.bind(from, hl.dsp.send_shortcut({ mods = "", key = to }))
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
