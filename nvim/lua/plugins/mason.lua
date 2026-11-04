-- lua/plugins/mason.lua
return {
	"williamboman/mason.nvim",
	opts = {
		ui = {
			border = "rounded",
		},
		ensure_installed = {
			-- LSP Servers
			"clangd",
			"lua_ls",
			"bashls",
			-- "neocmakelsp",
			"pyright",
			"glow",
			"asm-lsp",

			-- Formatters (格式化工具)
			"stylua", -- for Lua
			"clang-format", -- for C/C++
			"black", -- for Python
			"isort", -- for Python imports
			"shfmt", -- for Shell scrip
			"prettier", -- for Web dev (js, ts, css, json, md, etc.)
			"asmfmt",

			-- Linters (代码检查工具)
			"cpplint",
			"ast-grep",
			"hint",
			-- "pylint",
			--
			-- Debugger
			"codelldb",
			"debugpy",
			"haskell-debug-adapter",
			-- Safety check
			"trivy",
		},
	},
}
