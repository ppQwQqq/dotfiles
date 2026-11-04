return {
	"numToStr/Comment.nvim",
	-- Keep this available from startup: the custom gc/<leader>c mappings are
	-- defined globally, so their first use must never depend on a BufRead event.
	lazy = false,
	config = function()
		local ft = require("Comment.ft")

		ft({ "cc", "cxx", "h", "hh", "hpp", "hxx", "cuh" }, { "//%s", "/*%s*/" })
		ft({ "asm", "assembly", "nasm" }, ";%s")
		ft.set("lhaskell", { "--%s", "{-%s-}" })

		require("Comment").setup({
			padding = true,
			sticky = true,
			mappings = require("core.keymaps").get_comment_mappings(),
			-- Neovim can report a successful Tree-sitter lookup with a nil parser
			-- for C/C++ buffers. Comment.nvim then emits only "[Comment.nvim] nil".
			-- Prefer its syntax-aware detection, but safely fall back to filetype.
			pre_hook = function(ctx)
				local ok, commentstring = pcall(ft.calculate, ctx)
				if ok and commentstring then
					return commentstring
				end
				return ft.get(vim.bo.filetype, ctx.ctype)
			end,
		})
	end,
}
