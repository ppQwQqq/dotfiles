-- lua/plugins/no_neck_pain.lua
-- Centered layout: when the tab has a single window, pad both sides so the
-- content sits centered in the editor; opening a split folds the padding
-- away, closing it rebalances — no manual width fiddling.
return {
	"shortcuts/no-neck-pain.nvim",
	cmd = "NoNeckPain",
	keys = {
		{ "<leader>un", "<cmd>NoNeckPain<CR>", desc = "Toggle Centered Layout" },
	},
	config = function()
		require("no-neck-pain").setup({
			-- centered content column width; splits inside it work as usual
			width = 110,
			-- rebalance automatically as windows open/close within the tab.
			-- NOTE: a table, not a boolean — sub-options go here, e.g.
			--   enableOnVimEnter = true, enableOnTabEnter = true,
			autocmds = {},
			-- keep side padding buffers fully silent (no scratch headers)
			buffers = {
				scratch = { enabled = false },
				setCursorLine = false,
			},
			-- our own keymap above; skip the plugin's leader maps
			mappings = { enabled = false },
			-- enableOnVimEnter = true,  -- uncomment to auto-enable at startup
			-- enableOnTabEnter = true,  -- uncomment to auto-enable per tab
		})
	end,
}
