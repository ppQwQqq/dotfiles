-- lua/plugins/terminal.lua
return {
	"akinsho/toggleterm.nvim",
	version = "*",
	lazy = false, -- 立即加载，确保终端随时可用
	config = function()
		local toggleterm = require("toggleterm")
		local terminal_theme = require("themes.terminal_monochrome")

		local function apply_terminal_window_style(winid)
			if not (winid and vim.api.nvim_win_is_valid(winid)) then
				return
			end

			local win_cfg = vim.api.nvim_win_get_config(winid)
			if win_cfg.relative ~= "" then
				vim.api.nvim_set_option_value(
					"winhighlight",
					"Normal:ToggleTermNormal,NormalNC:ToggleTermNormal,NormalFloat:ToggleTermNormal,FloatBorder:ToggleTermBorder,SignColumn:ToggleTermNormal,EndOfBuffer:ToggleTermNormal",
					{ scope = "local", win = winid }
				)
				vim.api.nvim_set_option_value("winblend", 0, { scope = "local", win = winid })
				vim.api.nvim_set_option_value("winbar", "", { scope = "local", win = winid })
			else
				vim.api.nvim_set_option_value(
					"winhighlight",
					"Normal:ToggleTermNormal,NormalNC:ToggleTermNormal,NormalFloat:ToggleTermNormal,SignColumn:ToggleTermNormal,EndOfBuffer:ToggleTermNormal",
					{ scope = "local", win = winid }
				)
			end
		end

		-- ==================== Toggleterm 主配置 ====================
		toggleterm.setup({
			on_open = function(term)
				apply_terminal_window_style(term.window)
				vim.schedule(function()
					apply_terminal_window_style(term.window)
				end)
				vim.defer_fn(function()
					apply_terminal_window_style(term.window)
				end, 80)
			end,
			-- 终端大小
			size = function(term)
				if term.direction == "horizontal" then
					return vim.o.lines * 0.3 -- 30% 屏幕高度
				elseif term.direction == "vertical" then
					return vim.o.columns * 0.4 -- 40% 屏幕宽度
				end
			end,

			-- 快捷键
			open_mapping = require("core.keymaps").get_toggleterm_open_mapping(),

			-- 行为配置
			persist_size = true, -- 保持终端大小
			persist_mode = true, -- 保持插入/正常模式
			auto_scroll = true, -- 自动滚动到新输出
			insert_mappings = true, -- 插入模式下也可使用映射
			terminal_mappings = true, -- 终端模式下使用 Neovim 映射
			close_on_exit = true, -- 进程退出时自动关闭

			-- 方向配置
			direction = "horizontal",
			shade_terminals = false, -- 关闭额外着色，配合透明背景
			shading_factor = 2, -- 着色强度

			-- 浮动终端配置
			float_opts = {
				border = "curved",
				width = 120,
				height = 30,
				winblend = 0, -- 轻度透明（降低混合避免发黑）
				winhighlight = "Normal:ToggleTermNormal,NormalNC:ToggleTermNormal,NormalFloat:ToggleTermNormal,FloatBorder:ToggleTermBorder,SignColumn:ToggleTermNormal,EndOfBuffer:ToggleTermNormal",
				title_pos = "center", -- 标题位置
			},

			-- Shell 配置
			shell = vim.o.shell, -- 使用系统默认 shell
			start_in_insert = true, -- 打开时自动进入插入模式
		})

		-- ==================== 终端实例定义 ====================
		local Terminal = require("toggleterm.terminal").Terminal

		-- 底部水平终端
		local bottom_term = Terminal:new({
			direction = "horizontal",
			shade = false,
			on_open = function(term)
				apply_terminal_window_style(term.window)
			end,
		})

		-- 右侧垂直终端
		local right_term = Terminal:new({
			direction = "vertical",
			shade = false,
			on_open = function(term)
				apply_terminal_window_style(term.window)
			end,
		})

		-- 浮动终端
		local float_term = Terminal:new({
			direction = "float",
			shade = false,
			on_open = function(term)
				apply_terminal_window_style(term.window)
			end,
		})

		-- Lazygit 终端
		local lazygit = Terminal:new({
			cmd = "lazygit",
			dir = "git_dir",
			direction = "float",
			hidden = true,
			float_opts = {
				border = "curved",
				width = 120,
				height = 30,
			},
			on_open = function(term)
				apply_terminal_window_style(term.window)
				vim.notify("Lazygit opened", vim.log.levels.INFO)
			end,
			on_close = function()
				vim.notify("Lazygit closed", vim.log.levels.INFO)
			end,
		})

		-- Python REPL 终端
		local python_repl = Terminal:new({
			cmd = "python3",
			direction = "float",
			hidden = true,
			float_opts = {
				border = "curved",
				title = "Python REPL",
			},
			on_open = function(term)
				apply_terminal_window_style(term.window)
			end,
		})

		-- Node.js REPL 终端
		local node_repl = Terminal:new({
			cmd = "node",
			direction = "float",
			hidden = true,
			float_opts = {
				border = "curved",
				title = "Node REPL",
			},
			on_open = function(term)
				apply_terminal_window_style(term.window)
			end,
		})

		-- 构建终端 (用于编译项目)
		local build_term = Terminal:new({
			direction = "horizontal",
			shade = false,
			on_open = function(term)
				apply_terminal_window_style(term.window)
				vim.notify("Build terminal opened", vim.log.levels.INFO)
			end,
		})

		-- ==================== 黑白终端主题 ====================
		local function apply_terminal_highlights()
			terminal_theme.apply()
		end

		apply_terminal_highlights()
		vim.api.nvim_create_autocmd("ColorScheme", {
			pattern = "*",
			callback = apply_terminal_highlights,
			desc = "Reapply monochrome terminal theme",
		})
		vim.api.nvim_create_autocmd("VimEnter", {
			pattern = "*",
			callback = function()
				apply_terminal_highlights()
				vim.defer_fn(function()
					apply_terminal_highlights()
				end, 120)
			end,
			desc = "Apply terminal highlights after startup",
		})
		vim.api.nvim_create_autocmd("User", {
			pattern = "VeryLazy",
			callback = function()
				apply_terminal_highlights()
				vim.defer_fn(function()
					apply_terminal_highlights()
				end, 80)
			end,
			desc = "Reapply terminal highlights after VeryLazy",
		})
		vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter" }, {
			pattern = "term://*toggleterm#*",
			callback = function()
				local winid = vim.api.nvim_get_current_win()
				apply_terminal_window_style(winid)
				vim.defer_fn(function()
					apply_terminal_window_style(winid)
				end, 50)
			end,
			desc = "Reapply terminal window style on enter",
		})

		-- ==================== 自动命令 ====================
		-- 终端打开时自动进入插入模式
		vim.api.nvim_create_autocmd("TermOpen", {
			pattern = "*",
			callback = function()
				vim.opt_local.number = false
				vim.opt_local.relativenumber = false
				vim.opt_local.signcolumn = "no"
				vim.opt_local.spell = false
				apply_terminal_window_style(vim.api.nvim_get_current_win())

				local opts = { buffer = 0, silent = true }
				-- 终端模式滚动：<C-Up/Down> 半屏，<C-S-Up/Down> 5 行，<S-Up/Down> 1 行
				-- 先退出终端模式 (<C-\><C-n>)，再滚动，不自动回终端模式
				vim.keymap.set("t", "<C-Up>", [[<C-\><C-n><C-u>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll half-page up" }))
				vim.keymap.set("t", "<C-Down>", [[<C-\><C-n><C-d>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll half-page down" }))
				vim.keymap.set("t", "<C-S-Up>", [[<C-\><C-n>5<C-y>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll 5 lines up" }))
				vim.keymap.set("t", "<C-S-Down>", [[<C-\><C-n>5<C-e>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll 5 lines down" }))
				vim.keymap.set("t", "<S-Up>", [[<C-\><C-n><C-y>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll 1 line up" }))
				vim.keymap.set("t", "<S-Down>", [[<C-\><C-n><C-e>]], vim.tbl_extend("force", opts, { desc = "Terminal scroll 1 line down" }))
			end,
			desc = "Terminal Window Settings",
		})

		-- 终端关闭时清理
		vim.api.nvim_create_autocmd("TermClose", {
			pattern = "*",
			callback = function()
				vim.notify("Terminal closed", vim.log.levels.DEBUG)
			end,
			desc = "Terminal Close Notification",
		})

		-- ==================== 实用函数 ====================
		-- 发送命令到终端
		_G.send_to_terminal = function(cmd, term)
			term = term or bottom_term
			if not term:is_open() then
				term:toggle()
			end
			term:send(cmd, 1)
		end

		-- 创建用户命令
		vim.api.nvim_create_user_command("SendToTerm", function(opts)
			send_to_terminal(opts.args)
		end, {
			desc = "Send command to terminal",
			nargs = "+",
		})


		-- 快速构建命令
		vim.api.nvim_create_user_command("QuickBuild", function()
			local ft = vim.bo.filetype
			local build_cmd = {
				c = "gcc -o %< %",
				cpp = "g++ -std=c++20 -o %< %",
				cuda = "nvcc -o %< %",
				lua = "lua %",
				python = "python3 %",
				go = "go build %",
				rust = "cargo build",
			}

			if build_cmd[ft] then
				send_to_terminal(build_cmd[ft], build_term)
			else
				vim.notify("No build command for " .. ft, vim.log.levels.WARN)
			end
		end, {
			desc = "Quick build current file",
		})
	end,
}
