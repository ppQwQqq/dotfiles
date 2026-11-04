-- lua/plugins/gitsigns.lua
return {
	"lewis6991/gitsigns.nvim",
	event = { "BufReadPre", "BufNewFile" },
	opts = function()
		local signs = {
			add = { text = "▎" },
			change = { text = "▎" },
			delete = { text = "" },
			topdelete = { text = "" },
			changedelete = { text = "▎" },
			untracked = { text = "▎" },
		}

		local excluded_dirs = {
			"/.cache/",
			"/.mypy_cache/",
			"/.pytest_cache/",
			"/.ruff_cache/",
			"/.stack-work/",
			"/.venv/",
			"/venv/",
			"/node_modules/",
			"/build/",
			"/CMakeFiles/",
			"/dist-newstyle/",
			"/__pycache__/",
		}

		local function should_attach(bufnr)
			local name = vim.api.nvim_buf_get_name(bufnr)
			if name == "" then
				return false
			end

			local normalized = name:gsub("\\", "/")
			for _, dir in ipairs(excluded_dirs) do
				if normalized:find(dir, 1, true) then
					return false
				end
			end

			local uv = vim.uv or vim.loop
			local stat = uv.fs_stat(name)
			if stat and stat.size > 2 * 1024 * 1024 then
				return false
			end

			return true
		end

		return {
			-- ==================== 外观配置 ====================
			signs = signs,
			signs_staged = signs,
			signs_staged_enable = true,
			signcolumn = true, -- 始终显示符号列
			numhl = false, -- 禁用行号高亮（减少视觉干扰）
			linehl = false, -- 禁用整行高亮
			word_diff = false, -- 禁用词级差异（性能考虑）
			sign_priority = 6,

			-- ==================== 性能优化 ====================
			watch_gitdir = {
				enable = true,
				follow_files = true,
			},
			attach_to_untracked = false,
			current_line_blame = false, -- 按需用 <leader>hB 开启
			current_line_blame_opts = {
				virt_text = true,
				virt_text_pos = "eol",
				delay = 1000,
				ignore_whitespace = true,
				virt_text_priority = 100,
				use_focus = true,
			},
			current_line_blame_formatter = " 󰊢 <author>, <author_time:%Y-%m-%d> - <summary>",
			max_file_length = 20000, -- 超过该行数时不附加
			on_attach = should_attach,

			-- ==================== 更新配置 ====================
			update_debounce = 200, -- 减少频繁更新

			-- ==================== Diff 配置 ====================
			diff_opts = {
				internal = true, -- 使用内部 diff 算法（更快）
			},

			-- ==================== 预览配置 ====================
			preview_config = {
				border = "rounded",
				style = "minimal",
				relative = "cursor",
				row = 0,
				col = 1,
			},
		}
	end,

	-- ==================== 自动命令 ====================
	config = function(_, opts)
		local gitsigns = require("gitsigns")
		gitsigns.setup(opts)

		-- ==================== 高亮配置 ====================
		local function apply_gitsigns_highlights()
			vim.api.nvim_set_hl(0, "GitSignsAdd", { fg = "#98c379", bg = "none" })
			vim.api.nvim_set_hl(0, "GitSignsChange", { fg = "#e5c07b", bg = "none" })
			vim.api.nvim_set_hl(0, "GitSignsDelete", { fg = "#e06c75", bg = "none" })
			vim.api.nvim_set_hl(0, "GitSignsChangedelete", { fg = "#d19a66", bg = "none" })
			vim.api.nvim_set_hl(0, "GitSignsUntracked", { fg = "#6b7a8f", bg = "none" })
			vim.api.nvim_set_hl(0, "GitSignsCurrentLineBlame", { fg = "#6b7a8f", bg = "none", italic = true })
		end

		apply_gitsigns_highlights()
		vim.api.nvim_create_autocmd("ColorScheme", {
			callback = apply_gitsigns_highlights,
			desc = "Reapply Gitsigns highlights",
		})
	end,
}
