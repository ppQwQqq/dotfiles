local M = {}

M.colors = {
	background = "#000000",
	foreground = "#f2f2f2",
	border = "#8a8a8a",
	cursor = "#ffffff",
}

function M.apply()
	local colors = M.colors
	local normal = { fg = colors.foreground, bg = colors.background }
	local border = { fg = colors.border, bg = colors.background }

	vim.api.nvim_set_hl(0, "ToggleTerm", normal)
	vim.api.nvim_set_hl(0, "ToggleTermNormal", normal)
	vim.api.nvim_set_hl(0, "ToggleTermBorder", border)
	vim.api.nvim_set_hl(0, "ToggleTermFloat", normal)
	vim.api.nvim_set_hl(0, "ToggleTermFloatBorder", border)
	vim.api.nvim_set_hl(0, "TermNormal", normal)
	vim.api.nvim_set_hl(0, "TermNormalNC", normal)
	vim.api.nvim_set_hl(0, "TermCursor", { fg = colors.background, bg = colors.cursor })
	vim.api.nvim_set_hl(0, "TermCursorNC", { fg = colors.background, bg = colors.border })
end

return M

