-- Doxygen keyword highlighting: paints background highlights over doxygen
-- commands (`\brief`, `@param`, `\return`, ...) inside doc comments.
-- Commands are grouped by role (doc/param/return/admonish/ref/code) and each
-- group gets its own bg color. Pure Lua (regex scan + extmarks), no
-- treesitter parser dependency. Scans are debounced on TextChanged and
-- skipped for huge buffers.
local M = {}

--- Highlight groups per command role; colors live in apply_hl()
local GROUP_HL = {
	doc = "DoxygenKeywordDoc",       -- structure/sectioning commands
	param = "DoxygenKeywordParam",   -- parameter documentation
	ret = "DoxygenKeywordReturn",    -- return/exception documentation
	admonish = "DoxygenKeywordAdmonish", -- note/warning/todo etc.
	ref = "DoxygenKeywordRef",       -- cross references
	code = "DoxygenKeywordCode",     -- code blocks
}

--- keyword (without leading `\`/`@`) -> role. `return`/`throw` are reserved
--- words in Lua so they are added via bracket syntax below.
local KEYWORDS = {
	brief = "doc", details = "doc", mainpage = "doc", file = "doc",
	author = "doc", date = "doc", version = "doc",
	section = "doc", subsection = "doc", subsubsection = "doc",
	anchor = "doc", name = "doc",

	param = "param", tparam = "param",

	retval = "ret", exception = "ret",

	note = "admonish", warning = "admonish", attention = "admonish",
	bug = "admonish", todo = "admonish", test = "admonish",
	deprecated = "admonish",

	see = "ref", sa = "ref", ref = "ref", example = "ref", copydoc = "ref",

	code = "code", endcode = "code", verbatim = "code", endverbatim = "code",
}
KEYWORDS["return"] = "ret"
KEYWORDS["throw"] = "ret"

--- Doc-comment context: `///`, `//!`, `/**` openers, ` * ` continuation
--- lines and ` */` closers. Checked per line so `@param` in strings/code
--- is left alone. (Lua patterns have no alternation, hence the OR chain.)
local function is_comment_line(line)
	return line:match("^%s*///") ~= nil
		or line:match("^%s*//!") ~= nil
		or line:match("^%s*/%*") ~= nil
		or line:match("^%s*%*") ~= nil
end

local ns
local opts = { filetypes = { "c", "cpp", "cuda", "glsl", "hlsl" }, max_lines = 8000, debounce_ms = 200 }

local function apply_hl()
	-- tokyonight-family palette: each role gets a distinct bg, fg matches
	-- the role's hue; bold keeps the short keywords readable
	vim.api.nvim_set_hl(0, GROUP_HL.doc,      { fg = "#bb9af7", bg = "#2f334d", bold = true }) -- purple
	vim.api.nvim_set_hl(0, GROUP_HL.param,    { fg = "#7aa2f7", bg = "#1f3455", bold = true }) -- blue
	vim.api.nvim_set_hl(0, GROUP_HL.ret,      { fg = "#9ece6a", bg = "#253a2a", bold = true }) -- green
	vim.api.nvim_set_hl(0, GROUP_HL.admonish, { fg = "#e0af68", bg = "#44372b", bold = true }) -- amber
	vim.api.nvim_set_hl(0, GROUP_HL.ref,      { fg = "#73daca", bg = "#1d3b45", bold = true }) -- teal
	vim.api.nvim_set_hl(0, GROUP_HL.code,     { fg = "#c0caf5", bg = "#3b4261", bold = true }) -- grey-blue
end

local function refresh(buf)
	if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
		return
	end
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, opts.max_lines, false)
	for i, line in ipairs(lines) do
		if is_comment_line(line) then
			local pos = 1
			while true do
				local s, e, word = line:find("([@\\]%a+)", pos)
				if not s then
					break
				end
				local group = KEYWORDS[word:sub(2)]
				if group then
					vim.api.nvim_buf_set_extmark(buf, ns, i - 1, s - 1, {
						end_row = i - 1,
						end_col = e,
						hl_group = GROUP_HL[group],
						priority = 150,
					})
				end
				pos = e + 1
			end
		end
	end
end

local function schedule(buf)
	if vim.b[buf]._doxygen_scheduled then
		return
	end
	vim.b[buf]._doxygen_scheduled = true
	vim.defer_fn(function()
		if vim.api.nvim_buf_is_valid(buf) then
			vim.b[buf]._doxygen_scheduled = nil
		end
		refresh(buf)
	end, opts.debounce_ms)
end

function M.setup(user_opts)
	opts = vim.tbl_extend("force", opts, user_opts or {})
	ns = vim.api.nvim_create_namespace("DoxygenHl")
	apply_hl()
	local group = vim.api.nvim_create_augroup("DoxygenHl", { clear = true })
	vim.api.nvim_create_autocmd("ColorScheme", {
		group = group,
		callback = apply_hl,
		desc = "Reapply Doxygen keyword highlights",
	})
	-- FileType must be watched too: it fires after BufReadPost, so a pure
	-- BufReadPost hook would never see the filetype on first open
	vim.api.nvim_create_autocmd({ "FileType", "BufReadPost", "BufNewFile", "TextChanged", "TextChangedI" }, {
		group = group,
		callback = function(args)
			if vim.tbl_contains(opts.filetypes, vim.bo[args.buf].filetype) then
				schedule(args.buf)
			end
		end,
		desc = "Debounced doxygen keyword rescan",
	})
	vim.api.nvim_create_autocmd({ "BufUnload", "BufDelete" }, {
		group = group,
		callback = function(args)
			vim.api.nvim_buf_clear_namespace(args.buf, ns, 0, -1)
		end,
		desc = "Clear doxygen extmarks on buffer close",
	})
end

return M
