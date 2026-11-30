return {
	"folke/which-key.nvim",
	event = "VeryLazy",
	init = function()
		vim.o.timeout = true
		vim.o.timeoutlen = 500
	end,
	opts = {
		keys = {
			scroll_down = "<A-j>",
			scroll_up = "<A-k>",
		},
	},
}
