vim.opt.winblend = 0
vim.opt.pumblend = 0

return {
	{
		"folke/tokyonight.nvim",
		lazy = false,
		priority = 1000,
		config = function()
			require("tokyonight").setup({
				style = "night",
				transparent = true,
				terminal_colors = true,
				styles = {
					comments = { italic = true },
					keywords = { italic = true },
					functions = { bold = true },
					variables = {},
					sidebars = "transparent",
					floats = "transparent",
				},
				sidebars = { "qf", "help", "terminal", "packer", "nvim-tree", "telescope" },
				day_brightness = 0.3,
				hide_inactive_statusline = false,
				dim_inactive = false,
				lualine_bold = true,
				on_highlights = function(hl, colors)
					hl.Normal = { bg = "none", ctermbg = "none" }
					hl.NormalNC = { bg = "none" }
					hl.NormalFloat = { bg = "none" }
					-- default comment #565f89 is nearly invisible on the night bg;
					-- lift it a few steps brighter (still muted blue-grey)
					hl.Comment = { fg = "#7c87b8" }
					hl.FloatBorder = { fg = colors.comment, bg = "none" }
					hl.WinSeparator = { fg = colors.comment, bg = "none" }
					hl.LineNr = { fg = "#666699", bold = false }
					hl.CursorLineNr = { fg = colors.teal, bg = colors.bg_highlight, bold = true }
					hl.CursorLine = { bg = colors.bg_highlight }
					hl.Pmenu = { bg = colors.bg_dark, fg = colors.fg }
					hl.PmenuSel = { bg = colors.bg_highlight, fg = colors.fg, bold = true }
					hl.Search = { bg = colors.orange, fg = colors.bg }
					hl.IncSearch = { bg = colors.yellow, fg = colors.bg, bold = true }
					hl.Visual = { bg = colors.bg_visual }
					hl.MatchParen = { fg = colors.yellow, bold = true }
				end,
			})

			vim.cmd.colorscheme("tokyonight")
		end,
	},
	{
		"fenetikm/falcon",
		lazy = true,
	},
	{
		"NLKNguyen/papercolor-theme",
		lazy = true,
	},
	{
		"morhetz/gruvbox",
		lazy = true,
		config = function()
			vim.g.gruvbox_contrast_dark = "hard"
			vim.g.gruvbox_contrast_light = "hard"
		end,
	},
	{
		"sainnhe/gruvbox-material",
		lazy = true,
		config = function()
			vim.g.gruvbox_material_background = "hard"
			vim.g.gruvbox_material_foreground = "original"
			vim.g.gruvbox_material_enable_italic = 1
			vim.g.gruvbox_material_better_performance = 1
		end,
	},
}
