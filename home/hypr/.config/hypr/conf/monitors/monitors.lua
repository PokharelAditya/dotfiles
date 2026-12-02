------------------
---- MONITORS ----
------------------

require("monitors")
require("conf.monitors.eDP")

require("workspaces")

hl.on("monitor.added", function()
  hl.exec_cmd("systemctl --user restart skwd-walld.service")
end)

hl.on("monitor.removed", function()
  hl.exec_cmd("systemctl --user restart skwd-walld.service")
end)
