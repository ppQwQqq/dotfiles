-- lua/plugins/todo-comments.lua
return {
	"folke/todo-comments.nvim",
	event = { "BufReadPost", "BufNewFile" },
	cmd = { "TodoTelescope", "TodoTrouble", "TodoQuickFix", "TodoLocList" },
	dependencies = { "nvim-lua/plenary.nvim" },
	opts = {
		-- 关键词高亮
		highlight = {
			-- 在关键词后的冒号后也应用高亮
			after = "fg",
			-- 整个关键词都高亮
			keyword = "wide",
		},
		-- 为不同类型的关键词设置图标和颜色
		keywords = {
			FIX = {
				icon = " ",
				color = "error",
				alt = { "FIXME", "BUG", "FIXIT", "ISSUE" },
			},
			TODO = { icon = " ", color = "info" },
			HACK = { icon = " ", color = "warning" },
			WARN = { icon = " ", color = "warning", alt = { "WARNING", "CAUTION" } },
			PERF = { icon = "󰅒 ", color = "hint", alt = { "PERFORMANCE", "OPTIMIZE" } },
			NOTE = { icon = " ", color = "hint", alt = { "INFO", "Docs" } },
		},
		-- 搜索设置
		search = {
			command = "rg", -- 使用 ripgrep 进行搜索，速度更快
			args = {
				"--color=never",
				"--no-heading",
				"--with-filename",
				"--line-number",
				"--column",
			},
			-- 搜索模式: glob, literal, regexp
			pattern = [[\b(KEYWORDS):]],
		},
	},
}
