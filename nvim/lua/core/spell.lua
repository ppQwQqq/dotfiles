vim.opt.spelllang = { "en_us", "cjk" }

local spell_filetypes = {
	"markdown",
	"text",
	"gitcommit",
	"help",
	"org",
	"norg",
}

local group = vim.api.nvim_create_augroup("NativeSpellChecking", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = spell_filetypes,
	callback = function()
		-- Neovim's Treesitter highlighter honors @spell and @nospell captures,
		-- so comments and prose are checked without a decoration provider.
		vim.opt_local.spell = true
	end,
	desc = "Enable native spell checking for prose buffers",
})

