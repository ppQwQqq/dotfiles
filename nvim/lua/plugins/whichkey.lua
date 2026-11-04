-- lua/plugins/whichkey.lua
return {
	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		dependencies = {
			"nvim-tree/nvim-web-devicons",
		},
		opts = {
			plugins = {
				marks = true,
				registers = true,
				spelling = {
					enabled = true,
					suggestions = 20,
				},
			},
			icons = {
				breadcrumb = "»",
				separator = "➜",
				group = " ",
			},
			win = {
				border = "rounded",
				padding = { 1, 2, 1, 2 },
			},
			layout = {
				height = { min = 4, max = 25 },
				width = { min = 20, max = 50 },
				spacing = 5,
				align = "center",
			},
		},
	},
	{
		"matze/vim-move",
		init = function()
			vim.g.move_key_modifier = "Alt"
		end,
	},
	{
		"tpope/vim-sleuth",
	},
	{
		"RaafatTurki/hex.nvim",
		cmd = { "HexToggle", "HexDump", "HexAssemble" },
		config = function()
			require("hex").setup({})
		end,
	},
}
