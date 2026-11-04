-- lua/plugins/trouble.lua
return {
	"folke/trouble.nvim",
	dependencies = { "nvim-tree/nvim-web-devicons" },
	cmd = { "Trouble", "TroubleToggle", "TroubleRefresh" },
	opts = {
		-- ==================== 位置配置 ====================
		position = "bottom", -- 位置：bottom, top, left, right, float
		height = 15,   -- 面板高度（bottom/top）
		width = 60,    -- 面板宽度（left/right）
		min_width = 30, -- 最小宽度
		max_width = 120, -- 最大宽度

		-- ==================== 行为配置 ====================
		mode = "workspace_diagnostics", -- 默认模式
		auto_open = false, -- 不自动打开
		auto_close = false, -- 不自动关闭
		auto_preview = true, -- 光标移动时自动预览
		auto_jump = false, -- 禁用自动跳转（避免意外跳转）
		auto_refresh = true, -- 自动刷新
		persist = true, -- 保持状态
		fold_open = " ", -- 折叠打开图标
		fold_closed = " ", -- 折叠关闭图标
		group = true, -- 分组显示
		padding = true, -- 内边距
		keys = require("core.keymaps").get_trouble_keys(),

		-- ==================== 图标配置 ====================
		icons = {
			error = " ",
			warning = " ",
			hint = "󰌵 ",
			information = " ",
			other = "﫠 ",
			-- 文件夹图标
			folder_closed = " ",
			folder_open = " ",
			-- 缩进指南
			indent = {
				top = "│ ",
				middle = "│ ",
				last = "└─",
			},
		},

		-- ==================== 符号配置 ====================
		signs = {
			error = "",
			warning = "",
			hint = "󰌵",
			information = "",
			other = "﫠",
		},

		-- ==================== 模式配置 ====================
		modes = {
			-- 工作区诊断
			workspace_diagnostics = {
				name = "Workspace Diagnostics",
				prefix = "",
				icon = " ",
				hl_group = "DiagnosticError",
			},
			-- 文档诊断
			diagnostics = {
				name = "Document Diagnostics",
				prefix = "",
				icon = " ",
				hl_group = "DiagnosticError",
			},
			-- 快速修复
			quickfix = {
				name = "Quickfix",
				prefix = "",
				icon = " ",
				hl_group = "DiagnosticError",
			},
			-- 位置列表
			loclist = {
				name = "Location List",
				prefix = "",
				icon = " ",
				hl_group = "DiagnosticError",
			},
			-- LSP 引用
			lsp_references = {
				name = "References",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
			-- LSP 定义
			lsp_definitions = {
				name = "Definitions",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
			-- LSP 类型定义
			lsp_type_definitions = {
				name = "Type Definitions",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
			-- LSP 实现
			lsp_implementations = {
				name = "Implementations",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
			-- 文档符号
			symbols = {
				name = "Document Symbols",
				prefix = "󰌗",
				icon = "󰌗 ",
				hl_group = "Normal",
			},
			-- LSP 文档符号
			lsp_document_symbols = {
				name = "Document Symbols",
				prefix = "󰌗",
				icon = "󰌗 ",
				hl_group = "Normal",
			},
			-- 工作区符号
			lsp_workspace_symbols = {
				name = "Workspace Symbols",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
			-- Git 状态
			git = {
				name = "Git Status",
				prefix = "",
				icon = " ",
				hl_group = "Normal",
			},
		},

		-- ==================== 过滤配置 ====================
		filter = {
			-- 默认不过滤
		},

		-- ==================== 排序配置 ====================
		sort = {
			"severity", -- 按严重程度排序
		},

		-- ==================== 预览配置 ====================
		preview = {
			type = "split", -- 预览类型：split, float, inline
			layout = "horizontal", -- 布局：horizontal, vertical
			width = 60,   -- 预览宽度
			height = 15,  -- 预览高度
		},

		-- ==================== 窗口配置 ====================
		win = {
			border = "rounded", -- 边框样式
			winblend = 0, -- 透明度
			highlight = {
				"Normal",
				"SignColumn",
				"CursorLine",
			},
		},

		-- ==================== 格式配置 ====================
		format = {
			-- 自定义格式
			cwd = { icon = " " },
			filename = true,
			message = true,
		},

		-- ==================== 性能配置 ====================
		performance = {
			cache = true, -- 启用缓存
			throttle = 50, -- 节流时间
		},
	},
	config = function(_, opts)
		local trouble = require("trouble")
		trouble.setup(opts)

		-- ==================== 高亮配置 ====================
		vim.api.nvim_set_hl(0, "TroubleNormal", { fg = "#abb2bf", bg = "#2c313a" })
		vim.api.nvim_set_hl(0, "TroubleText", { fg = "#abb2bf", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleTitle", { fg = "#61afef", bg = "none", bold = true })
		vim.api.nvim_set_hl(0, "TroubleLocation", { fg = "#6b7a8f", bg = "none", italic = true })
		vim.api.nvim_set_hl(0, "TroubleSource", { fg = "#6b7a8f", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleCode", { fg = "#98c379", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleIndent", { fg = "#3e4452", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleFoldIcon", { fg = "#61afef", bg = "none" })
		vim.api.nvim_set_hl(0, "TroublePreview", { fg = "#abb2bf", bg = "#2c313a" })
		vim.api.nvim_set_hl(0, "TroublePreviewLine", { bg = "#3e4452" })

		-- 诊断相关高亮
		vim.api.nvim_set_hl(0, "TroubleError", { fg = "#e06c75", bg = "none", bold = true })
		vim.api.nvim_set_hl(0, "TroubleWarning", { fg = "#e5c07b", bg = "none", bold = true })
		vim.api.nvim_set_hl(0, "TroubleInformation", { fg = "#61afef", bg = "none", bold = true })
		vim.api.nvim_set_hl(0, "TroubleHint", { fg = "#c678dd", bg = "none", bold = true })
		vim.api.nvim_set_hl(0, "TroubleOther", { fg = "#abb2bf", bg = "none" })

		-- Git 相关高亮
		vim.api.nvim_set_hl(0, "TroubleGitAdded", { fg = "#98c379", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleGitModified", { fg = "#e5c07b", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleGitDeleted", { fg = "#e06c75", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleGitRenamed", { fg = "#c678dd", bg = "none" })
		vim.api.nvim_set_hl(0, "TroubleGitUntracked", { fg = "#6b7a8f", bg = "none" })

		-- ==================== 自动命令 ====================
		-- Trouble 打开时自动调整窗口
		vim.api.nvim_create_autocmd("User", {
			pattern = "TroubleOpened",
			callback = function()
				vim.opt_local.number = false
				vim.opt_local.relativenumber = false
				vim.opt_local.signcolumn = "no"
				vim.opt_local.spell = false
				vim.opt_local.wrap = false
			end,
			desc = "Trouble Window Settings",
		})

		-- Trouble 关闭时清理
		vim.api.nvim_create_autocmd("User", {
			pattern = "TroubleClosed",
			callback = function()
				vim.notify("Trouble closed", vim.log.levels.DEBUG)
			end,
			desc = "Trouble Close Notification",
		})

		-- ==================== 实用函数 ====================
		-- 快速跳转到下一个错误
		_G.trouble_next_error = function()
			trouble.next({ skip_groups = true, jump = true })
		end

		-- 快速跳转到上一个错误
		_G.trouble_prev_error = function()
			trouble.previous({ skip_groups = true, jump = true })
		end

		-- 创建用户命令
		vim.api.nvim_create_user_command("TroubleNextError", function()
			_G.trouble_next_error()
		end, { desc = "Jump to next error in Trouble" })

		vim.api.nvim_create_user_command("TroublePrevError", function()
			_G.trouble_prev_error()
		end, { desc = "Jump to previous error in Trouble" })
	end,
}
