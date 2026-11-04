return {
	"lukas-reineke/indent-blankline.nvim",
	main = "ibl",
	event = { "BufReadPost", "BufNewFile" },
	opts = {
		debounce = 200,
		viewport_buffer = {
			min = 30,
			max = 300,
		},
		indent = {
			char = "▏",
			tab_char = "▏",
			highlight = "IblIndent",
			smart_indent_cap = true,
			repeat_linebreak = false,
		},
		scope = {
			enabled = false,
		},
		whitespace = {
			remove_blankline_trail = true,
		},
		exclude = {
			filetypes = {
				"help",
				"alpha",
				"dashboard",
				"neo-tree",
				"NvimTree",
				"Trouble",
				"lazy",
				"mason",
				"notify",
				"noice",
				"TelescopePrompt",
				"TelescopeResults",
				"toggleterm",
				"qf",
				"man",
				"checkhealth",
				"gitcommit",
				"lspinfo",
				"startify",
			},
			buftypes = {
				"terminal",
				"nofile",
				"prompt",
				"quickfix",
			},
		},
	},
	config = function(_, opts)
		local hooks = require("ibl.hooks")

		hooks.register(hooks.type.HIGHLIGHT_SETUP, function()
			vim.api.nvim_set_hl(0, "IblIndent", { fg = "#3b4252", nocombine = true })
			vim.api.nvim_set_hl(0, "IblWhitespace", { fg = "#3b4252", nocombine = true })
		end)

		require("ibl").setup(opts)

		vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
			callback = function(args)
				if vim.api.nvim_buf_line_count(args.buf) > 20000 then
					require("ibl").setup_buffer(args.buf, { enabled = false })
				end
			end,
			desc = "Disable indent guides in very large buffers",
		})
	end,
}
