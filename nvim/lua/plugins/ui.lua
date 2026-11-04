-- lua/plugins/ui.lua
return {
	-- ==================== Bufferline 标签栏 ====================
	{
		"akinsho/bufferline.nvim",
		event = "VeryLazy",
		opts = {
			options = {
				mode = "buffers",
				separator_style = "slant",
				numbers = "ordinal",
				cycle_prev_next_with_mouse_wheel = true,
				mouse_clicks = true,
				mouse_wheel = true,

				close_command = "bdelete! %d",
				right_mouse_command = "bdelete! %d",
				middle_mouse_command = nil,

				offsets = {
					{
						filetype = "NvimTree",
						text = "󰙅 File Explorer",
						text_align = "center",
						highlight = "NvimTreeNormal",
						separator = true,
					},
				},

				diagnostics = "nvim_lsp",
				diagnostics_update_in_insert = false,
				diagnostics_indicator = function(count, level)
					local icon = ({
						[vim.diagnostic.severity.ERROR] = " ",
						[vim.diagnostic.severity.WARN] = " ",
						[vim.diagnostic.severity.INFO] = " ",
						[vim.diagnostic.severity.HINT] = "󰌵 ",
					})[level] or ""
					return " " .. icon .. count
				end,

				color_icons = true,
				show_buffer_icons = true,
				show_buffer_close_icons = false,
				show_close_icon = false,
				close_icon = "",
				left_trunc_marker = "",
				right_trunc_marker = "",

				always_show_bufferline = true,
				show_tab_indicators = true,
				show_duplicate_prefix = true,
				duplicates_across_groups = true,
				auto_toggle_bufferline = true,
				persist_buffer_sort = true,
				move_wraps_at_ends = true,

				hover = {
					enabled = true,
					delay = 200,
					reveal = { "close" },
				},

				sort_by = "insert_after_current",
				indicator = {
					icon = "▎",
					style = "icon",
				},

				max_name_length = 28,
				max_prefix_length = 20,
				tab_size = 20,
				truncate_names = true,

				enforce_regular_tabs = false,
				highlight_close_button = false,
				highlight_icon_bg = false,
				icon_pinned = "",
				minimum_padding = 1,
				maximum_padding = 4,
				maximum_length = vim.o.columns - 20,
				select_window = true,

				groups = {
					options = {
						toggle_hidden_on_enter = true,
					},
					items = {
						{
							name = "Tests",
							highlight = { fg = "#98c379", sp = "#98c379", underline = true },
							auto_close = false,
							priority = 1,
							matcher = function(buf)
								return buf.name:match("_test") or buf.name:match("test_")
							end,
						},
						{
							name = "Docs",
							highlight = { fg = "#61afef", sp = "#61afef", underline = true },
							auto_close = false,
							priority = 2,
							matcher = function(buf)
								return buf.name:match("%.md$") or buf.name:match("%.txt$")
							end,
						},
					},
				},

				custom_areas = {
					right = function()
						local result = {}
						local time = os.date("%H:%M")
						table.insert(result, { text = "󰥔 " .. time, fg = "#7aa2f7", bg = "#1f2335" })
						return result
					end,
				},
			},
		},
	},

	-- ==================== 单词高亮 ====================
	{
		"RRethy/vim-illuminate",
		event = "CursorHold",
		opts = {
			providers = { "lsp", "treesitter", "regex" },
			delay = 150,
			under_cursor = true,
			min_count_to_highlight = 2,
			filetypes_denylist = {
				"NvimTree",
				"Telescope",
				"alpha",
				"dashboard",
				"lazy",
				"mason",
				"toggleterm",
				"trouble",
				"noice",
			},
			modes_allowlist = { "n", "v", "o" },
			large_file_cutoff = 2000,
			large_file_overrides = {
				providers = { "lsp" },
				delay = 300,
			},
		},
		config = function(_, opts)
			require("illuminate").configure(opts)
			vim.api.nvim_set_hl(0, "IlluminatedWordText", { bg = "#3e4452" })
			vim.api.nvim_set_hl(0, "IlluminatedWordRead", { bg = "#3e4452" })
			vim.api.nvim_set_hl(0, "IlluminatedWordWrite", { bg = "#3e4452", underline = true })
		end,
	},

	-- ==================== 输入框美化 ====================
	{
		"stevearc/dressing.nvim",
		event = "VeryLazy",
		opts = {
			input = {
				enabled = true,
				default_prompt = "❯ ",
				prompt_align = "left",
				relative = "editor",
				border = "rounded",
				win_options = {
					winblend = 6,
					winhighlight = "NormalFloat:NormalFloat,FloatBorder:FloatBorder,FloatTitle:Title",
				},
			},
			select = {
				enabled = true,
				backend = { "telescope", "builtin" },
				telescope = {
					theme = require("telescope.themes").get_dropdown({
						border = true,
					}),
				},
				builtin = {
					border = "rounded",
					win_options = {
						winblend = 6,
						winhighlight = "NormalFloat:NormalFloat,FloatBorder:FloatBorder,CursorLine:PmenuSel,Search:None",
					},
				},
			},
		},
	},

	-- ==================== 现代消息系统 ====================
	{
		"folke/noice.nvim",
		event = "VeryLazy",
		dependencies = {
			"MunifTanjim/nui.nvim",
			"rcarriga/nvim-notify",
		},
		opts = {
			cmdline = {
				enabled = true,
				view = "cmdline_popup",
				format = {
					cmdline = { pattern = "^:", icon = "", lang = "vim" },
					search_down = { kind = "search", pattern = "^/", icon = " ", lang = "regex" },
					search_up = { kind = "search", pattern = "^%?", icon = " ", lang = "regex" },
					filter = { pattern = "^:%s*!", icon = "$", lang = "bash" },
					lua = { pattern = "^:%s*lua%s+", icon = "", lang = "lua" },
					help = { pattern = "^:%s*he?l?p?%s+", icon = "󰋖" },
					input = {},
				},
			},
			messages = {
				enabled = true,
				view = "mini",
				view_error = "notify",
				view_warn = "notify",
				view_history = "messages",
			},
			popupmenu = {
				enabled = true,
				backend = "nui",
			},
			notify = {
				enabled = true,
				view = "notify",
			},
			lsp = {
				override = {
					["vim.lsp.util.convert_input_to_markdown_lines"] = true,
					["vim.lsp.util.stylize_markdown"] = true,
					["cmp.entry.get_documentation"] = true,
				},
				progress = {
					enabled = true,
					view = "mini",
				},
				message = {
					enabled = true,
					view = "notify",
				},
				signature = {
					enabled = false, -- 禁用 noice 的签名提示 (由 cmp 的 nvim_lsp_signature_help 源处理)
				},
			},
			presets = {
				bottom_search = true,
				command_palette = true,
				long_message_to_split = true,
				inc_rename = true,
				lsp_doc_border = true,
			},
		},
	},

	-- ==================== 通知系统 ====================
	{
		"rcarriga/nvim-notify",
		event = "VeryLazy",
		opts = {
			stages = "fade_in_slide_out",
			timeout = 2800,
			background_colour = "#1f2335",
			fps = 60,
			max_height = function()
				return math.floor(vim.o.lines * 0.75)
			end,
			max_width = function()
				return math.floor(vim.o.columns * 0.75)
			end,
			icons = {
				ERROR = "",
				WARN = "",
				INFO = "",
				DEBUG = "",
				TRACE = "✎",
			},
			render = "wrapped-compact",
			top_down = true,
			minimum_width = 50,
			on_open = function(win)
				vim.api.nvim_win_set_config(win, { zindex = 60 })
			end,
		},
		config = function(_, opts)
			local notify = require("notify")
			notify.setup(opts)
			vim.notify = notify

			vim.api.nvim_set_hl(0, "NotifyBackground", { bg = "#1f2335" })
			vim.api.nvim_set_hl(0, "NotifyERRORBorder", { fg = "#e06c75" })
			vim.api.nvim_set_hl(0, "NotifyWARNBorder", { fg = "#e5c07b" })
			vim.api.nvim_set_hl(0, "NotifyINFOBorder", { fg = "#61afef" })
			vim.api.nvim_set_hl(0, "NotifyDEBUGBorder", { fg = "#c678dd" })
			vim.api.nvim_set_hl(0, "NotifyTRACEBorder", { fg = "#56b6c2" })
			vim.api.nvim_set_hl(0, "NotifyERRORIcon", { fg = "#e06c75" })
			vim.api.nvim_set_hl(0, "NotifyWARNIcon", { fg = "#e5c07b" })
			vim.api.nvim_set_hl(0, "NotifyINFOIcon", { fg = "#61afef" })
			vim.api.nvim_set_hl(0, "NotifyDEBUGIcon", { fg = "#c678dd" })
			vim.api.nvim_set_hl(0, "NotifyTRACEIcon", { fg = "#56b6c2" })
			vim.api.nvim_set_hl(0, "NotifyERRORTitle", { fg = "#e06c75", bold = true })
			vim.api.nvim_set_hl(0, "NotifyWARNTitle", { fg = "#e5c07b", bold = true })
			vim.api.nvim_set_hl(0, "NotifyINFOTitle", { fg = "#61afef", bold = true })
			vim.api.nvim_set_hl(0, "NotifyDEBUGTitle", { fg = "#c678dd", bold = true })
			vim.api.nvim_set_hl(0, "NotifyTRACETitle", { fg = "#56b6c2", bold = true })
		end,
	},

	-- ==================== 滚动条 ====================
	{
		"petertriho/nvim-scrollbar",
		-- pinned to v1: upstream v2 (issue #121) reworks the marks API;
		-- revisit the migration when the config here gets a real rework
		branch = "v1",
		event = "BufReadPost",
		dependencies = {
			"lewis6991/gitsigns.nvim",
			"kevinhwang91/nvim-hlslens",
		},
		opts = {
			show = true,
			show_in_active_only = false,
			set_highlights = true,
			folds = 1000,
			max_lines = false,
			hide_if_all_visible = false,
			throttle_ms = 80,
			handle = {
				text = " ",
				color = "#4b5263",
				cblend = 12,
				highlight = "CursorColumn",
				hide_if_all_visible = true,
			},
			marks = {
				Cursor = {
					text = "●",
					priority = 0,
					color = "#7aa2f7",
					highlight = "Cursor",
				},
				Search = {
					text = { "-", "=" },
					priority = 1,
					color = "#e5c07b",
					highlight = "Search",
				},
				Error = {
					text = { "▓", "░" },
					priority = 2,
					color = "#e06c75",
					highlight = "DiagnosticError",
				},
				Warn = {
					text = { "▓", "░" },
					priority = 3,
					color = "#e5c07b",
					highlight = "DiagnosticWarn",
				},
				Info = {
					text = { "▓", "░" },
					priority = 4,
					color = "#61afef",
					highlight = "DiagnosticInfo",
				},
				Hint = {
					text = { "▓", "░" },
					priority = 5,
					color = "#c678dd",
					highlight = "DiagnosticHint",
				},
				GitAdd = {
					text = "┆",
					priority = 6,
					color = "#98c379",
					highlight = "GitSignsAdd",
				},
				GitChange = {
					text = "┆",
					priority = 7,
					color = "#e5c07b",
					highlight = "GitSignsChange",
				},
				GitDelete = {
					text = "┆",
					priority = 8,
					color = "#e06c75",
					highlight = "GitSignsDelete",
				},
			},
			excluded_buftypes = {
				"terminal",
				"prompt",
				"popup",
			},
			excluded_filetypes = {
				"TelescopePrompt",
				"noice",
				"alpha",
				"dashboard",
				"NvimTree",
				"lazy",
				"mason",
				"trouble",
				"toggleterm",
			},
			handlers = {
				cursor = true,
				diagnostic = true,
				gitsigns = true,
				handle = true,
				search = true,
				ale = false,
			},
		},
		config = function(_, opts)
			require("scrollbar").setup(opts)
			require("scrollbar.handlers.search").setup()
			require("scrollbar.handlers.gitsigns").setup()
		end,
	},

	-- ==================== 代码小地图 ====================
	{
		"gorbit99/codewindow.nvim",
		event = "BufReadPost",
		opts = {
			active_in_terminals = false,
			auto_enable = false,
			exclude_filetypes = {
				"help",
				"dashboard",
				"NvimTree",
				"Trouble",
				"lazy",
				"mason",
				"notify",
				"toggleterm",
				"TelescopePrompt",
				"alpha",
			},
			minimap_width = 12,
			use_lsp = true,
			use_treesitter = true,
			use_git = true,
			width_multiplier = 4,
			z_index = 1,
			show_cursor = true,
			window_border = "rounded",
			preview_window = true,
			preview_content = "code",
			relative = "editor",
		},
	},

	-- ==================== 背景着色 ====================
	{
		"levouh/tint.nvim",
		event = "VeryLazy",
		opts = {
			tint_factor = 0.15,
			highlights = {
				Normal = false,
				NormalNC = false,
				NormalFloat = false,
				CursorLine = false,
				CursorLineNr = false,
				SignColumn = false,
			},
			pattern = {
				"^NvimTree$",
				"^lazy$",
				"^mason$",
				"^toggleterm.*",
				"^trouble$",
				"^Telescope",
			},
		},
	},

	-- ==================== 缩进线 (美化版) ====================
	{
		"echasnovski/mini.nvim",
		version = false,
		event = { "BufReadPost", "BufNewFile" },
		config = function()
			local indentscope = require("mini.indentscope")
			indentscope.setup({
				symbol = "▏",
				options = {
					try_as_border = true,
					border = "top",
				},
				draw = {
					animation = indentscope.gen_animation.none(),
					delay = 0,
				},
			})

			local function set_indentscope_hl()
				vim.api.nvim_set_hl(0, "MiniIndentscopeSymbol", { fg = "#4b5263", nocombine = true })
				vim.api.nvim_set_hl(0, "MiniIndentscopeBorder", { fg = "#7aa2f7", nocombine = true })
			end

			set_indentscope_hl()
			vim.api.nvim_create_autocmd("ColorScheme", {
				callback = set_indentscope_hl,
				desc = "Reapply indentscope highlights",
			})

			vim.api.nvim_create_autocmd({ "FileType" }, {
				pattern = {
					"help",
					"dashboard",
					"alpha",
					"NvimTree",
					"lazy",
					"mason",
					"trouble",
					"toggleterm",
					"TelescopePrompt",
					"notify",
					"noice",
					"qf",
					"man",
				},
				callback = function()
					vim.b.miniindentscope_disable = true
				end,
			})
		end,
	},

	-- ===== Customize Startup Outlook =====
	{
		"goolord/alpha-nvim",
		event = "VimEnter",
		config = function()
			local dashboard = require("alpha.themes.dashboard")
			dashboard.section.header.val = {
				" ██████╗ ██████╗  ██████╗ ██╗    ██╗ ██████╗  ██████╗  ██████╗ ",
				" ██╔══██╗██╔══██╗██╔═══██╗██║    ██║██╔═══██╗██╔═══██╗██╔═══██╗",
				" ██████╔╝██████╔╝██║   ██║██║ █╗ ██║██║   ██║██║   ██║██║   ██║",
				" ██╔═══╝ ██╔═══╝ ██║▄▄ ██║██║███╗██║██║▄▄ ██║██║▄▄ ██║██║▄▄ ██║",
				" ██║     ██║     ╚██████╔╝╚███╔███╔╝╚██████╔╝╚██████╔╝╚██████╔╝",
				" ╚═╝     ╚═╝      ╚══▀▀═╝  ╚══╝╚══╝  ╚══▀▀═╝  ╚══▀▀═╝  ╚══▀▀═╝ ",
			}

			dashboard.section.buttons.val = require("core.keymaps").get_alpha_dashboard_buttons(dashboard)

			dashboard.section.footer.val = {
				"",
				"  Happy hacking with Neovim",
			}

			dashboard.section.header.opts.hl = "Type"
			dashboard.section.buttons.opts.hl = "Keyword"
			dashboard.section.footer.opts.hl = "Comment"

			require("alpha").setup(dashboard.config)
		end,
	},
}
