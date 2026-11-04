return {
	"karb94/neoscroll.nvim",
	event = "VeryLazy",
	opts = {
		mappings = require("core.keymaps").get_neoscroll_mappings(),
		hide_cursor = true,
		stop_eof = true,
		respect_scrolloff = false,
		cursor_scrolls_alone = true,
		easing = "quadratic",
	},
}
