-- lua/plugins/zen-mode.lua
return {
	"folke/zen-mode.nvim",
	cmd = "ZenMode",
	config = function()
		require("zen-mode").setup({
			-- ==================== 窗口配置 ====================
			window = {
				-- 宽度（可以是数字、字符串或函数）
				width = 0.85, -- 85% 编辑器宽度
				-- 高度（可以是数字、字符串或函数）
				height = 1, -- 100% 编辑器高度
				-- 行号选项
				options = {
					number = false, -- 隐藏行号
					relativenumber = false, -- 隐藏相对行号
					cursorline = true, -- 保持光标行高亮
					cursorcolumn = false, -- 隐藏垂直光标列
					signcolumn = "no", -- 隐藏符号列
					list = false, -- 隐藏空白字符
					wrap = false, -- 不自动换行
					linebreak = false, -- 不在单词间断行
					spell = false, -- 禁用拼写检查
					foldcolumn = "0", -- 隐藏折叠列
					foldenable = false, -- 禁用折叠
				},
			},

			-- ==================== 回调函数 ====================
			-- 进入 Zen 模式时
			on_open = function(win)
				vim.notify("Zen Mode Enabled", vim.log.levels.INFO)
				-- 禁用背景着色
				if package.loaded["tint"] then
					require("tint").toggle(false)
				end
				-- 隐藏状态栏
				vim.opt.laststatus = 0
				-- 隐藏标签栏
				vim.opt.showtabline = 0
				-- 隐藏行号
				vim.opt.number = false
				vim.opt.relativenumber = false
				-- 保持 LSP 功能
				vim.lsp.inlay_hint.enable(false)
			end,

			-- 退出 Zen 模式时
			on_close = function(win)
				vim.notify("Zen Mode Disabled", vim.log.levels.INFO)
				-- 恢复背景着色
				if package.loaded["tint"] then
					require("tint").toggle(true)
				end
				-- 恢复状态栏
				vim.opt.laststatus = 3
				-- 恢复标签栏
				vim.opt.showtabline = 2
				-- 恢复行号
				vim.opt.number = true
				vim.opt.relativenumber = true
				-- 恢复 LSP Inlay Hints
				vim.lsp.inlay_hint.enable(true)
			end,

			-- ==================== 插件集成 ====================
			plugins = {
				-- 禁用 Gitsigns（减少干扰）
				gitsigns = {
					enabled = false,
				},

				-- 禁用 Tmux 集成
				tmux = {
					enabled = false,
				},

				-- WezTerm 集成（如果使用 WezTerm）
				wezterm = {
					enabled = false,
					-- font = "+2", -- 增加字体大小
					-- padding = { left = 15, right = 15, top = 15, bottom = 15 },
				},

				-- Kitty 集成（如果使用 Kitty）
				kitty = {
					enabled = false,
					-- font = "+2",
					-- padding = { left = 15, right = 15, top = 15, bottom = 15 },
				},

				-- Alacritty 集成
				alacritty = {
					enabled = true,
				},

				-- 禁用 Twilight（代码淡化）
				twilight = {
					enabled = false,
				},

				-- 禁用 LSP 诊断
				diagnostics = {
					enabled = false,
				},

				-- 禁用 Inlay Hints
				inlay_hints = {
					enabled = false,
				},
			},

			-- ==================== 布局配置 ====================
			layout = {
				-- 布局类型：center, left, right
				type = "center",
				-- 左侧边距
				left_margin = 0,
				-- 右侧边距
				right_margin = 0,
			},

			-- ==================== 背景配置 ====================
			-- 背景颜色（可以是颜色字符串或高亮组）
			bg = "#1a1b26",
			-- 背景透明度
			backdrop = 0,

			-- ==================== 其他配置 ====================
			-- 是否记住上次的大小
			persist_size = true,
			-- 是否自动调整大小
			autosize = true,
		})

		-- ==================== 高亮配置 ====================
		vim.api.nvim_set_hl(0, "ZenModeWindow", { bg = "#1a1b26" })
		vim.api.nvim_set_hl(0, "ZenModeBackdrop", { bg = "#1a1b26" })

		-- ==================== 自动命令 ====================
		-- Zen 模式进入/退出时自动调整
		vim.api.nvim_create_autocmd("User", {
			pattern = "ZenModeEnter",
			callback = function()
				-- 禁用不必要的 UI 元素
				vim.opt.showmode = false
				vim.opt.ruler = false
				vim.opt.cmdheight = 0
				vim.opt.scrolloff = 999 -- 保持光标在屏幕中央
			end,
			desc = "Zen Mode Enter Settings",
		})

		vim.api.nvim_create_autocmd("User", {
			pattern = "ZenModeLeave",
			callback = function()
				-- 恢复 UI 元素
				vim.opt.showmode = true
				vim.opt.ruler = true
				vim.opt.cmdheight = 1
				vim.opt.scrolloff = 10
			end,
			desc = "Zen Mode Leave Settings",
		})

		-- ==================== 实用函数 ====================
		-- 快速切换到不同宽度
		_G.zen_mode_width = function(width)
			vim.cmd("ZenMode " .. tostring(width))
		end

		-- 创建用户命令
		vim.api.nvim_create_user_command("ZenModeNarrow", function()
			_G.zen_mode_width(60)
		end, { desc = "Zen Mode Narrow (60 chars)" })

		vim.api.nvim_create_user_command("ZenModeWide", function()
			_G.zen_mode_width(120)
		end, { desc = "Zen Mode Wide (120 chars)" })

		vim.api.nvim_create_user_command("ZenModeFull", function()
			_G.zen_mode_width(0)
		end, { desc = "Zen Mode Full Width" })
	end,
}
