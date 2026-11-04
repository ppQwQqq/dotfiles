-- Vertical guides for LLVM-style comment bars (`//===- ... -===//`).
-- Manual toggle (default <leader>uB): while active, 'colorcolumn' rails are
-- painted at the opening/closing segments' start/end of the most recent bar
-- line the cursor touched. Off a bar line the rails STAY visible (frozen at
-- the last seen bar), so they double as alignment guides anywhere in the
-- file — they only follow the cursor when it lands on another bar. Toggling
-- off restores the previous colorcolumn.
local M = {}

local default_cc = ""

-- Line looks like a doc bar: starts with `//`/`///` immediately followed by
-- bar chars, and ends with bar chars + `//`. The middle may hold file header
-- text ("//===- lexer.hpp - ... ---*- C++ -*-===//").
local function bar_columns(line)
	local s_start, s_end = line:find("^%s*//+[%-=]+")
	if not s_start then
		return nil
	end
	local e_start, e_end = line:find("[%-=]+/+%s*$")
	if not e_start or e_end - s_start + 1 < 15 then
		return nil
	end
	return { s_start, s_end, e_start, e_end }
end

local function set_rails(win, cols)
	local rails, seen = {}, {}
	for _, c in ipairs(cols) do
		if not seen[c] then
			seen[c] = true
			rails[#rails + 1] = c
		end
	end
	table.sort(rails)
	vim.api.nvim_set_option_value("colorcolumn", table.concat(rails, ","), { win = win })
end

local function update()
	local win = vim.api.nvim_get_current_win()
	if not vim.w[win].bar_guides then
		return
	end
	local ok, line = pcall(vim.api.nvim_get_current_line)
	local cols = ok and line and bar_columns(line) or nil
	if cols then
		vim.w[win].bar_rails = cols
		set_rails(win, cols)
	end
	-- off a bar line: keep the last rails painted (sticky alignment guides)
end

function M.toggle()
	local win = vim.api.nvim_get_current_win()
	if vim.w[win].bar_guides then
		vim.w[win].bar_guides = nil
		vim.w[win].bar_rails = nil
		vim.api.nvim_set_option_value("colorcolumn", default_cc, { win = win })
	else
		vim.w[win].bar_guides = true
		update()
	end
end

function M.setup()
	default_cc = vim.api.nvim_get_option_value("colorcolumn", { scope = "global" })
	local group = vim.api.nvim_create_augroup("CommentBarGuides", { clear = true })
	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufEnter", "WinEnter" }, {
		group = group,
		callback = update,
		desc = "Follow cursor with bar guides while the toggle is active",
	})
end

return M
