-- lua/plugins/telescope.lua
return {
	{
		"nvim-telescope/telescope.nvim",
		cmd = "Telescope",
		dependencies = {
			"nvim-lua/plenary.nvim",
			{
				"nvim-telescope/telescope-fzf-native.nvim",
				build = "make",
				cond = function()
					return vim.fn.executable("make") == 1
				end,
			},
			"nvim-telescope/telescope-ui-select.nvim",
			"nvim-tree/nvim-web-devicons",
		},
		config = function()
			local telescope = require("telescope")
			local actions = require("telescope.actions")
			local action_state = require("telescope.actions.state")
			local keymaps = require("core.keymaps")

			-- ==================== 加载 FZF 扩展 ====================
			local fzf_ok, _ = pcall(telescope.load_extension, "fzf")
			if not fzf_ok then
				vim.notify("telescope-fzf-native not loaded. Run :Lazy sync telescope-fzf-native.nvim",
					vim.log.levels.WARN)
			end

			-- ==================== 加载 UI Select 扩展 ====================
			telescope.load_extension("ui-select")

			-- ==================== Telescope 主配置 ====================
			telescope.setup({
				-- ==================== 默认配置 ====================
				defaults = {
					-- 视觉配置
					winblend = 0,
					border = true,
					borderchars = { "─", "│", "─", "│", "╭", "╮", "╯", "╰" },
					prompt_prefix = "   ",
					selection_caret = "  ",
					entry_prefix = "   ",
					initial_mode = "insert",
					selection_strategy = "reset",
					sorting_strategy = "ascending",
					layout_strategy = "horizontal",
					layout_config = {
						horizontal = {
							prompt_position = "top",
							preview_width = 0.55,
							results_width = 0.8,
						},
						vertical = {
							mirror = false,
						},
						width = 0.87,
						height = 0.80,
						preview_cutoff = 120,
					},

					-- 映射配置 (修复：移除无效动作)
					mappings = keymaps.get_telescope_mappings(actions),

					-- 文件忽略模式
					file_ignore_patterns = {
						"node_modules",
						"vendor",
						"%.git",
						"build",
						"dist",
						"__pycache__",
						"%.cache",
						"%.log",
						"%.lock",
						"%.min%.js",
						"%.min%.css",
						"%.map",
					},

					-- 路径配置
					path_display = {
						"smart",
						"truncate",
					},

					-- 预览配置
					preview = {
						check_mime_type = true,
						filesize_limit = 5, -- MB
						hide_on_startup = false,
						timeout = 200,
						treesitter = true,
						msg_bg_fillchar = "╱",
					},

					-- 历史记录配置
					history = {
						path = vim.fn.stdpath("data") .. "/telescope_history",
						limit = 100,
					},

					-- 缓存配置
					cache_picker = {
						num_pickers = 5,
						limit_entries = 1000,
					},

					-- 动态预览标题
					dynamic_preview_title = true,

					-- Git 配置
					git_worktrees = nil,
				},

				-- ==================== Pickers 特定配置 ====================
				pickers = {
					-- 文件搜索
					find_files = {
						theme = "dropdown",
						previewer = true,
						hidden = true,
						follow_symlinks = false,
						layout_config = {
							horizontal = {
								preview_width = 0.6,
								mirror = true,
							},
						},
					},

					-- 实时 grep
					live_grep = {
						theme = "ivy",
						additional_args = { "--hidden", "--glob", "!.git/*" },
						max_results = 1000,
					},

					-- 缓冲区搜索
					buffers = {
						theme = "dropdown",
						sort_lastused = true,
						sort_mru = true,
						ignore_current_buffer = true,
						mappings = keymaps.get_telescope_buffer_mappings(actions),
					},

					-- Git 文件
					git_files = {
						theme = "dropdown",
						previewer = true,
						hidden = true,
						show_untracked = true,
					},

					-- Git commits
					git_commits = {
						theme = "ivy",
						previewer = true,
					},

					-- Git bcommits
					git_bcommits = {
						theme = "ivy",
						previewer = true,
					},

					-- LSP 文档符号
					lsp_document_symbols = {
						theme = "dropdown",
						previewer = false,
					},

					-- LSP 工作区符号
					lsp_workspace_symbols = {
						theme = "ivy",
						previewer = true,
					},

					-- 诊断
					diagnostics = {
						theme = "dropdown",
						previewer = true,
						initial_mode = "normal",
						layout_config = {
							preview_width = 0.5,
						},
					},

					-- 最近文件
					oldfiles = {
						theme = "dropdown",
						previewer = true,
						include_current_session = true,
					},

					-- 命令历史
					command_history = {
						theme = "dropdown",
						previewer = false,
					},

					-- 搜索历史
					search_history = {
						theme = "dropdown",
						previewer = false,
					},

					-- 寄存器
					registers = {
						theme = "dropdown",
						previewer = false,
					},

					-- 帮助标签
					help_tags = {
						theme = "dropdown",
						previewer = true,
					},

					-- 按键映射
					keymaps = {
						theme = "dropdown",
						previewer = false,
					},

					-- 颜色方案
					colorscheme = {
						theme = "dropdown",
						previewer = true,
						enable_preview = true,
					},

					-- 标记
					marks = {
						theme = "dropdown",
						previewer = false,
					},

					-- 跳转列表
					jumplist = {
						theme = "dropdown",
						previewer = false,
					},

					-- 更改列表
					changes = {
						theme = "dropdown",
						previewer = false,
					},

					-- 标签
					tags = {
						theme = "dropdown",
						previewer = true,
					},

				},

				-- ==================== 扩展配置 ====================
				extensions = {
					-- FZF 配置
					fzf = {
						fuzzy = true,
						override_generic_sorter = true,
						override_file_sorter = true,
						case_mode = "smart_case",
						fuzzy_filter = nil,
					},

					-- UI Select 配置
					["ui-select"] = {
						require("telescope.themes").get_dropdown({
							previewer = false,
							initial_mode = "normal",
						}),
					},
				},
			})

			-- ==================== 检查 bat 是否安装 ====================
			vim.schedule(function()
				if vim.fn.executable("bat") == 0 then
					vim.notify("Install bat for better preview: sudo apt install bat", vim.log.levels.WARN)
				end
			end)
		end,
	},
}
