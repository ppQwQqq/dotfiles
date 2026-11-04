return {
	"windwp/nvim-autopairs",
	event = "InsertEnter",
	config = function()
		local autopairs = require("nvim-autopairs")

		autopairs.setup({
			disable_filetype = {
				"TelescopePrompt",
				"DressingInput",
				"snacks_picker_input",
				"spectre_panel",
				"vim",
			},
			disable_in_macro = true,
			disable_in_visualblock = false,
			disable_in_replace_mode = true,
			ignored_next_char = [=[[%w%%%'%[%"%.%`%$]]=],
			enable_moveright = true,
			enable_afterquote = true,
			enable_check_bracket_line = true,
			enable_bracket_in_quote = true,
			break_undo = true,
			check_ts = true,
			ts_config = {
				lua = { "string", "source" },
				markdown = { "fenced_code_block", "inline_code" },
				python = { "string" },
				bash = { "string" },
				sh = { "string" },
				haskell = { "string" },
			},
			map_cr = true,
			map_bs = true,
			map_c_h = false,
			map_c_w = false,
			fast_wrap = {
				map = require("core.keymaps").get_autopairs_fast_wrap_key(),
				chars = { "{", "[", "(", '"', "'", "`" },
				pattern = [=[[%'%"%)%>%]%)%}%,]]=],
				end_key = "$",
				keys = "qwertyuiopzxcvbnmasdfghjkl",
				check_comma = true,
				highlight = "Search",
				highlight_grey = "Comment",
			},
		})

		local ok, cmp = pcall(require, "cmp")
		if ok then
			local cmp_autopairs = require("nvim-autopairs.completion.cmp")
			cmp.event:on("confirm_done", cmp_autopairs.on_confirm_done({
				filetypes = {
					["*"] = {
						["("] = {
							kind = {
								cmp.lsp.CompletionItemKind.Function,
								cmp.lsp.CompletionItemKind.Method,
							},
						},
					},
					asm = false,
					assembly = false,
					gas = false,
					masm = false,
					nasm = false,
					vmasm = false,
					bash = false,
					cabal = false,
					haskell = false,
					lhaskell = false,
					markdown = false,
					sh = false,
				},
			}))
		end
	end,
}
