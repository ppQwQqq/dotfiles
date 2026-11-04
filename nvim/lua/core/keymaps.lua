local M = {}

local map = vim.keymap.set
vim.g.mapleader = " "
vim.g.maplocalleader = ","
vim.g.table_mode_map_leader = "<leader>t"

function M.get_cmp_mappings(cmp, luasnip)
	return cmp.mapping.preset.insert({
		["<C-k>"] = cmp.mapping.select_prev_item(),
		["<C-j>"] = cmp.mapping.select_next_item(),
		["<C-n>"] = cmp.mapping.select_next_item(),
		["<C-p>"] = cmp.mapping.select_prev_item(),
		["<C-b>"] = cmp.mapping.scroll_docs(-4),
		["<C-f>"] = cmp.mapping.scroll_docs(4),
		["<C-Space>"] = cmp.mapping.complete(),
		["<C-e>"] = cmp.mapping.abort(),
		["<CR>"] = cmp.mapping.confirm({
			behavior = cmp.ConfirmBehavior.Replace,
			select = false,
		}),
		["<Tab>"] = cmp.mapping(function(fallback)
			if cmp.visible() then
				cmp.select_next_item()
			elseif luasnip.expand_or_jumpable() then
				luasnip.expand_or_jump()
			else
				fallback()
			end
		end, { "i", "s" }),
		["<S-Tab>"] = cmp.mapping(function(fallback)
			if cmp.visible() then
				cmp.select_prev_item()
			elseif luasnip.jumpable(-1) then
				luasnip.jump(-1)
			else
				fallback()
			end
		end, { "i", "s" }),
	})
end

-- Plugin-local mappings live here as factories so plugin specs only describe
-- plugin behavior. They receive plugin APIs where needed to avoid eager loads.
function M.get_telescope_mappings(actions)
	return {
		i = {
			["<Esc>"] = actions.close,
			["<C-j>"] = actions.move_selection_next,
			["<C-k>"] = actions.move_selection_previous,
			["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
			["<C-l>"] = actions.send_to_loclist + actions.open_loclist,
			["<C-c>"] = actions.close,
			["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
			["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
			["<C-u>"] = actions.results_scrolling_up,
			["<C-d>"] = actions.results_scrolling_down,
			["<C-f>"] = actions.preview_scrolling_down,
			["<C-b>"] = actions.preview_scrolling_up,
		},
		n = {
			q = actions.close,
			["<Esc>"] = actions.close,
			j = actions.move_selection_next,
			k = actions.move_selection_previous,
			["<C-j>"] = actions.move_selection_next,
			["<C-k>"] = actions.move_selection_previous,
			["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
			["<C-l>"] = actions.send_to_loclist + actions.open_loclist,
			["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
			["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
			["<C-u>"] = actions.results_scrolling_up,
			["<C-d>"] = actions.results_scrolling_down,
			["<C-f>"] = actions.preview_scrolling_down,
			["<C-b>"] = actions.preview_scrolling_up,
			["*"] = actions.toggle_all,
			["-"] = actions.drop_all,
			a = actions.toggle_all,
			d = actions.delete_buffer,
			["?"] = actions.which_key,
		},
	}
end

function M.get_telescope_buffer_mappings(actions)
	return { n = { d = actions.delete_buffer } }
end

function M.get_neoscroll_mappings()
	return { "<C-u>", "<C-d>", "<C-b>", "<C-f>", "zt", "zz", "zb" }
end

function M.get_comment_mappings()
	return { basic = false, extra = false }
end

function M.get_autopairs_fast_wrap_key()
	return "<M-e>"
end

function M.get_toggleterm_open_mapping()
	return [[<C-\>]]
end

function M.get_rip_substitute_mappings()
	return {
		abort = "q",
		confirmAndSubstituteInBuffer = "<CR>",
		confirmAndSubstituteInCwd = "<S-CR>",
	}
end

function M.get_symbols_outline_mappings()
	return {
		close = { "<Esc>", "q" },
		goto_location = "<CR>",
		focus_location = "o",
		hover_symbol = "K",
		rename_symbol = "r",
		code_actions = "a",
		toggle_preview = "<Tab>",
	}
end

function M.get_trouble_keys()
	return {
		q = "close",
		o = "jump_close",
		r = "refresh",
		["<Esc>"] = "cancel",
		["<CR>"] = "jump",
		["<C-s>"] = "jump_split",
		["<C-v>"] = "jump_vsplit",
		p = "preview",
		P = "toggle_preview",
		zM = "fold_close_all",
		zR = "fold_open_all",
	}
end

function M.get_alpha_dashboard_buttons(dashboard)
	return {
		dashboard.button("f", "󰈞  Find file", ":Telescope find_files <CR>"),
		dashboard.button("r", "󰄉  Recent files", ":Telescope oldfiles <CR>"),
		dashboard.button("g", "󰈬  Live grep", ":Telescope live_grep <CR>"),
		dashboard.button("c", "  Config", ":e ~/.config/nvim/init.lua <CR>"),
		dashboard.button("q", "󰗼  Quit", ":qa<CR>"),
	}
end

function M.setup_bin_manual_mappings(buf, win, copy_command)
	map("n", "q", function()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end, { buffer = buf, silent = true, desc = "Close binary tools manual" })

	map("n", "y", copy_command, {
		buffer = buf,
		silent = true,
		desc = "Copy command under cursor",
	})
end

-- Enable System clipboard
vim.opt.clipboard:append("unnamedplus")

------------------------------------------
-- Basic Edit Operations
------------------------------------------

-- Clipboard Operations
map({ "n", "v" }, "<C-c>", '"+y', { desc = "Copy to System Clipboard" })
map({ "n", "v" }, "<C-x>", '"+d', { desc = "Clip to System Clipboard" })
map("n", "CC", '"+yy', { desc = "Copy the Line to System Clipboard" })
map("i", "<C-v>", "<C-r>+", { desc = "Paste from System Clipboard" })

-- Delete Operations (With Blackhole Register)
map("n", "dd", '"_dd', { desc = "Delete Current Line" })
map("n", "D", '"_D', { desc = "Delete to Tail" })
map("v", "d", '"_d', { desc = "Delete Selected" })
map("n", "dw", 'vb"_d', { desc = "Delete One Word" })

-- Indent Operations
map("n", "<Tab>", ">>", { noremap = true, silent = true, desc = "Indent Right" })
map("n", "<Leader><lt>", "<<", { noremap = true, silent = true, desc = "Indent Left" })

-- Smart Tab Completion
map("i", "<Tab>", function()
	local col = vim.fn.col(".") - 1
	if col == 0 or vim.fn.getline("."):sub(col, col):match("%s") then
		return "<Tab>"
	else
		return "<C-n>"
	end
end, { expr = true, desc = "Smart Tab Completion" })

-- Cursor Move
map({ "n", "v" }, "H", "^", { desc = "Cursor To Head" })
map({ "n", "v" }, "L", "$", { desc = "Cursor To Tail" })

-- File Operations
map("n", "<Leader>w", "<cmd>w<CR>", { desc = "Save File" })

-- Undo/Redo
map("n", "U", "<C-r>", { desc = "Redo" })
map("n", "<C-z>", "u", { desc = "Undo" })

-- Select Operations
map("n", "<C-a>", "gg0vG$", { desc = "Select All" })
map("i", "<C-a>", "<C-o>gg<C-o>0<C-o>v<C-o>G<C-o>$", { desc = "Select All (Insert Mode)" })
map("n", "<Leader>vv", "V", { desc = "Select Current Line" })

------------------------------------------
-- Windows and Tabs Management
------------------------------------------

-- Windows Navigation
map("n", "<Leader>h", "<C-w>h", { desc = "Navigate to Left" })
map("n", "<Leader>j", "<C-w>j", { desc = "Navigate to Bottom" })
map("n", "<Leader>k", "<C-w>k", { desc = "Navigate to Top" })
map("n", "<Leader>l", "<C-w>l", { desc = "Navigate to Right" })

-- Windows Split
map("n", "<Leader>sh", ":split<CR>", { desc = "Split Horizontal" })
map("n", "<Leader>sv", ":vsplit<CR>", { desc = "Split Vertical" })

-- Resize Window
map("n", "<C-left>", ":vertical resize -5<CR>", { desc = "Decrease window width" })
map("n", "<C-right>", ":vertical resize +5<CR>", { desc = "Increase window width" })

-- Terminal Resize
map("t", "<C-left>", [[<C-\><C-n>:vertical resize -5<CR>]], { desc = "Minimize Terminal Width" })
map("t", "<C-right>", [[<C-\><C-n>:vertical resize +5<CR>]], { desc = "Maximize Terminal Width" })

-- Tabs Control
map("n", "<Leader><Tab>o", ":tabnew<CR>", { desc = "New Tab" })
map("n", "<Leader><Tab>q", ":tabclose<CR>", { desc = "Close Current Tab" })
map("n", "<Leader><Tab>n", ":tabnext<CR>", { desc = "Next Tab" })
map("n", "<Leader><Tab>p", ":tabprevious<CR>", { desc = "Previous Tab" })

------------------------------------------
-- Scroll Control
------------------------------------------
map("n", "<C-Down>", "<C-e>", { noremap = true, desc = "Scroll Down" })
map("n", "<C-Up>", "<C-y>", { noremap = true, desc = "Scroll Up" })
map("n", "<C-j>", "5<C-e>", { noremap = true, desc = "Quick Scroll Down" })
map("n", "<C-k>", "5<C-y>", { noremap = true, desc = "Quick Scroll Up" })

------------------------------------------
-- Jump
------------------------------------------

-- Jump to Line
map("n", "<Leader>gl", function()
	local line = vim.fn.input("Jump to: ")
	if tonumber(line) then
		vim.api.nvim_win_set_cursor(0, { tonumber(line), 0 })
	else
		vim.notify("Invalid Line Number", vim.log.levels.WARN)
	end
end, { desc = "Jump to Line" })

------------------------------------------
-- LSP - Code Navigation
------------------------------------------

-- Basic Navigation
map("n", "<Leader>gd", vim.lsp.buf.definition, { desc = "Jump to Definition" })
map("n", "<Leader>gr", vim.lsp.buf.references, { desc = "Search Reference" })
map("n", "<Leader>gt", vim.lsp.buf.type_definition, { desc = "Jump to Type Definition" })
map("n", "gd", vim.lsp.buf.definition, { desc = "Jump to Definition (Short)" })
map("n", "K", vim.lsp.buf.hover, { desc = "Hover Documentation" })
map("n", "gr", vim.lsp.buf.references, { desc = "Search Reference (Short)" })

-- Code Operations
map("n", "<Leader>rn", vim.lsp.buf.rename, { desc = "Rename Symbols" })
map("n", "<Leader>ca", vim.lsp.buf.code_action, { desc = "Code Actions" })

------------------------------------------
-- LSP - Diagnostic Navigation
------------------------------------------

local function next_diagnostic()
	vim.diagnostic.jump({ count = 1, float = true })
end

local function previous_diagnostic()
	vim.diagnostic.jump({ count = -1, float = true })
end

map("n", "<Leader>dn", next_diagnostic, { desc = "Next Diagnostic" })
map("n", "<Leader>dp", previous_diagnostic, { desc = "Previous Diagnostic" })
map("n", "<Leader>dl", "<cmd>Telescope diagnostics<CR>", { desc = "Diagnostics List" })
map("n", "<Leader>di", vim.diagnostic.open_float, { desc = "Toggle Diagnostic Float" })

-- Quick diagnostic jump (without leader)
map("n", "]d", next_diagnostic, { desc = "Next Diagnostic (Quick)" })
map("n", "[d", previous_diagnostic, { desc = "Previous Diagnostic (Quick)" })

------------------------------------------
-- LSP - Clangd Specific (C/C++/CUDA)
------------------------------------------

-- 头文件/源文件切换
map("n", "<Leader>ch", function()
	local ft = vim.bo.filetype
	local c_like_files = { "c", "cpp", "cc", "cxx", "cuda", "cu", "h", "hpp", "hxx" }

	if not vim.tbl_contains(c_like_files, ft) then
		vim.notify("Not a C/C++/CUDA file", vim.log.levels.WARN)
		return
	end

	if pcall(vim.cmd, "ClangdSwitchSourceHeader") then
		return
	end

	local current_file = vim.api.nvim_buf_get_name(0)
	local source_exts = { cpp = true, cc = true, cxx = true, c = true, cu = true }
	local header_exts = { h = true, hh = true, hpp = true, hxx = true, cuh = true }
	local base, ext = current_file:match("^(.*)%.([^%.]+)$")
	if base and source_exts[ext] then
		vim.cmd.edit(base .. ".h")
	elseif base and header_exts[ext] then
		vim.cmd.edit(base .. ".cpp")
	else
		vim.notify("Could not find corresponding header/source file", vim.log.levels.WARN)
	end
end, { desc = "Switch Source/Header (Clangd)" })

-- Clangd 状态显示
map("n", "<Leader>cs", function()
	local clients = vim.lsp.get_clients({ bufnr = 0 })
	for _, client in ipairs(clients) do
		if client.name == "clangd" then
			local info = {
				"Clangd Status:",
				"  PID: " .. (client.process_id or "N/A"),
				"  Root: " .. (client.config.root_dir or "single file mode"),
			}
			vim.notify(table.concat(info, "\n"), vim.log.levels.INFO)
			return
		end
	end
	vim.notify("No clangd client found", vim.log.levels.WARN)
end, { desc = "Clangd Status" })

------------------------------------------
-- LSP - Inlay Hints (C/C++/CUDA)
------------------------------------------

map("n", "<Leader>th", function()
	local ft = vim.bo.filetype
	local c_like_files = { "c", "cpp", "cc", "cxx", "cuda", "cu", "h", "hpp", "hxx" }

	if not vim.tbl_contains(c_like_files, ft) then
		vim.notify("Inlay Hints only available for C/C++/CUDA", vim.log.levels.WARN)
		return
	end

	local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
	vim.lsp.inlay_hint.enable(not enabled, { bufnr = 0 })
	vim.notify(
		"Inlay Hints " .. (not enabled and "enabled" or "disabled"),
		vim.log.levels.INFO
	)
end, { desc = "Toggle Inlay Hints" })

------------------------------------------
-- LSP - Code Formatting
------------------------------------------

local function tool_path(name)
	local path = vim.fn.exepath(name)
	if path ~= "" then
		return path
	end

	local mason_path = vim.fn.stdpath("data") .. "/mason/bin/" .. name
	if vim.uv.fs_stat(mason_path) then
		return mason_path
	end

	return nil
end

local function has_lsp_formatter(filter)
	for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
		if client.server_capabilities.documentFormattingProvider and (not filter or filter(client)) then
			return true
		end
	end
	return false
end

local function format_with_lsp(filter)
	if not has_lsp_formatter(filter) then
		vim.notify("No LSP formatter available for this buffer", vim.log.levels.WARN)
		return
	end

	vim.lsp.buf.format({
		async = true,
		filter = filter,
	})
end

local function format_asm_buffer()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" then
		vim.notify("ASM formatter requires a file-backed buffer", vim.log.levels.WARN)
		return
	end

	local asmfmt = tool_path("asmfmt")
	if not asmfmt then
		vim.notify("No ASM formatter found. Install asmfmt or format manually.", vim.log.levels.WARN)
		return
	end

	if vim.bo.modified then
		vim.cmd.write()
	end

	local result = vim.system({ asmfmt, "-w", file }, { text = true }):wait()
	if result.code ~= 0 then
		vim.notify((result.stderr ~= "" and result.stderr or "asmfmt failed"), vim.log.levels.WARN)
		return
	end

	local view = vim.fn.winsaveview()
	vim.cmd.edit()
	vim.fn.winrestview(view)
	vim.notify("Formatted with asmfmt", vim.log.levels.INFO)
end

map("n", "<Leader>cf", function()
	local ft = vim.bo.filetype
	if ft == "python" then
		if not pcall(vim.cmd, "PythonFormat") then
			format_with_lsp()
		end
		return
	end

	local c_like_files = { "c", "cpp", "cc", "cxx", "cuda", "cu", "h", "hpp", "hxx" }
	local asm_files = { "asm", "assembly", "gas", "masm", "nasm", "vmasm" }

	if vim.tbl_contains(asm_files, ft) then
		format_asm_buffer()
		return
	end

	local is_c_like = vim.tbl_contains(c_like_files, ft)
	if not is_c_like then
		format_with_lsp()
		return
	end

	local clients = vim.lsp.get_clients({ bufnr = 0 })
	local has_clangd = false
	for _, client in ipairs(clients) do
		if client.name == "clangd" and client.server_capabilities.documentFormattingProvider then
			has_clangd = true
			break
		end
	end

	if has_clangd then
		vim.lsp.buf.format({
			async = true,
			filter = function(client)
				return client.name == "clangd"
			end,
		})
		vim.notify("Formatted with clangd LSP (using .clang-format)", vim.log.levels.INFO)
	else
		local clang_format = tool_path("clang-format")
		if not clang_format then
			vim.notify("clang-format is not installed", vim.log.levels.WARN)
			return
		end
		vim.system({ clang_format, "-i", "-style=file", vim.api.nvim_buf_get_name(0) }):wait()
		local view = vim.fn.winsaveview()
		vim.cmd("edit")
		vim.fn.winrestview(view)
		vim.notify("Formatted with clang-format CLI (using .clang-format)", vim.log.levels.INFO)
	end
end, { desc = "Format File (C/C++/CUDA use .clang-format)" })

map("n", "<Leader>cH", function()
	if not pcall(vim.cmd, "ClangdSwitchSourceHeader") then
		vim.notify("No clangd source/header switch command available", vim.log.levels.WARN)
	end
end, { silent = true, desc = "Switch Source/Header" })

map("n", "<Leader>cI", function()
	if not pcall(vim.cmd, "ClangdSymbolInfo") then
		vim.notify("No clangd symbol info command available", vim.log.levels.WARN)
	end
end, { silent = true, desc = "Clangd Symbol Info" })

map("v", "<Leader>cf", function()
	local ft = vim.bo.filetype
	local asm_files = { "asm", "assembly", "gas", "masm", "nasm", "vmasm" }
	if vim.tbl_contains(asm_files, ft) then
		vim.notify("ASM selection formatting is not configured", vim.log.levels.WARN)
		return
	end

	format_with_lsp()
end, { desc = "Format Selection" })

------------------------------------------
-- Other Tools
------------------------------------------

-- Nvim Tree
map("n", "<Leader>ftt", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle Nvim Filetree" })

------------------------------------------
-- TODO Tools
------------------------------------------

map("n", "<Leader>ft", "<cmd>TodoTelescope<CR>", { desc = "Find Todos (Telescope)" })
map("n", "]t", function()
	require("todo-comments").jump_next()
end, { desc = "Next Todo Comment" })
map("n", "[t", function()
	require("todo-comments").jump_prev()
end, { desc = "Previous Todo Comment" })

------------------------------------------
-- Markdown Tools
------------------------------------------

map("n", "<Leader>ci", function()
	vim.api.nvim_put({ "```", "```" }, "l", true, true)
	vim.api.nvim_command("normal! k")
end, { desc = "Insert Markdown code block" })

-- -- 保存时自动格式化（仅 C/C++/CUDA）
-- vim.api.nvim_create_autocmd("BufWritePre", {
-- 	pattern = { "*.c", "*.cpp", "*.cc", "*.cxx", "*.cu", "*.h", "*.hpp", "*.hxx" },
-- 	callback = function()
-- 		local clients = vim.lsp.get_clients({ bufnr = 0 })
-- 		for _, client in ipairs(clients) do
-- 			if client.name == "clangd" and client.server_capabilities.documentFormattingProvider then
-- 				vim.lsp.buf.format({ async = false, filter = function(c) return c.name == "clangd" end })
-- 				return
-- 			end
-- 		end
-- 	end,
-- 	desc = "Auto-format C/C++/CUDA on save",
-- })


------------------------------------------
-- which-key: 平铺浏览所有 leader 快捷键
------------------------------------------

-- <Space> 单击仍走 which-key 的按前缀逐层浏览;
-- <Space><Space> 直接把 leader 子树整体摊平显示(group 全部展开),
-- 不需要记住/逐个尝试 leading key。expand=true 交给 which-key 递归展开。
map("n", "<leader><leader>", function()
	require("which-key").show({ keys = "<leader>", expand = true })
end, { desc = "All Leader Keymaps (flattened)" })

------------------------------------------
-- Telescope - 文件搜索
------------------------------------------

map("n", "<leader>ff", function()
	require("telescope.builtin").find_files()
end, { desc = "Find Files" })

map("n", "<leader>fg", function()
	require("telescope.builtin").live_grep()
end, { desc = "Live Grep" })

map("n", "<leader>fb", function()
	require("telescope.builtin").buffers()
end, { desc = "Find Buffers" })

map("n", "<leader>fh", function()
	require("telescope.builtin").help_tags()
end, { desc = "Help Tags" })

map("n", "<leader>fr", function()
	require("telescope.builtin").oldfiles()
end, { desc = "Recent Files" })

map("n", "<leader>fk", function()
	require("telescope.builtin").keymaps()
end, { desc = "Keymaps" })

map("n", "<leader>fc", function()
	require("telescope.builtin").colorscheme({ enable_preview = true })
end, { desc = "Colorscheme" })

------------------------------------------
-- Telescope - Git 搜索
------------------------------------------

local function git_root()
	local file = vim.api.nvim_buf_get_name(0)
	local start = file ~= "" and vim.fs.dirname(file) or vim.uv.cwd()
	return vim.fs.root(start, ".git")
end

local function open_git_picker(name, opts)
	local root = git_root()
	if not root then
		vim.notify("No Git repository found for the current buffer or working directory", vim.log.levels.WARN)
		return
	end

	opts = vim.tbl_extend("force", { cwd = root }, opts or {})
	require("telescope.builtin")[name](opts)
end

map("n", "<leader>gS", function()
	open_git_picker("git_status")
end, { desc = "Git Status" })

map("n", "<leader>gC", function()
	open_git_picker("git_commits")
end, { desc = "Git Commits" })

map("n", "<leader>gB", function()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" or not vim.uv.fs_stat(file) then
		vim.notify("Git buffer history requires a file-backed buffer", vim.log.levels.WARN)
		return
	end
	open_git_picker("git_bcommits", { current_file = file })
end, { desc = "Git Buffer Commits" })

map("n", "<leader>gF", function()
	open_git_picker("git_files", { show_untracked = true })
end, { desc = "Git Files" })

map("n", "<leader>gD", function()
	open_git_picker("git_branches")
end, { desc = "Git Branches" })

------------------------------------------
-- Telescope - LSP 搜索
------------------------------------------

map("n", "<leader>fs", function()
	require("telescope.builtin").lsp_document_symbols()
end, { desc = "Document Symbols" })

map("n", "<leader>fS", function()
	require("telescope.builtin").lsp_workspace_symbols()
end, { desc = "Workspace Symbols" })

map("n", "<leader>fD", function()
	require("telescope.builtin").lsp_definitions()
end, { desc = "LSP Definitions" })

map("n", "<leader>fR", function()
	require("telescope.builtin").lsp_references()
end, { desc = "LSP References" })

map("n", "<leader>fI", function()
	require("telescope.builtin").lsp_implementations()
end, { desc = "LSP Implementations" })

map("n", "<leader>fT", function()
	require("telescope.builtin").lsp_type_definitions()
end, { desc = "LSP Type Definitions" })

------------------------------------------
-- Telescope - 诊断搜索
------------------------------------------

map("n", "<leader>fd", function()
	require("telescope.builtin").diagnostics()
end, { desc = "Diagnostics" })

map("n", "<leader>fB", function()
	require("telescope.builtin").diagnostics({ bufnr = 0 })
end, { desc = "Buffer Diagnostics" })

------------------------------------------
-- Telescope - 其他搜索
------------------------------------------

map("n", "<leader>fm", function()
	require("telescope.builtin").marks()
end, { desc = "Marks" })

map("n", "<leader>fj", function()
	require("telescope.builtin").jumplist()
end, { desc = "Jumplist" })

map("n", "<leader>fC", function()
	require("telescope.builtin").commands()
end, { desc = "Commands" })

map("n", "<leader>fH", function()
	require("telescope.builtin").command_history()
end, { desc = "Command History" })

map("n", "<leader>f/", function()
	require("telescope.builtin").search_history()
end, { desc = "Search History" })

map("n", "<leader>f:", function()
	require("telescope.builtin").command_history()
end, { desc = "Command History" })

map("n", "<leader>f\"", function()
	require("telescope.builtin").registers()
end, { desc = "Registers" })

map("n", "<leader>fz", function()
	if vim.fn.executable("ctags") == 0 then
		vim.notify("ctags is unavailable; showing LSP document symbols", vim.log.levels.INFO)
		require("telescope.builtin").lsp_document_symbols()
		return
	end
	require("telescope.builtin").tags()
end, { desc = "Tags" })

map("n", "<leader>fZ", function()
	if vim.fn.executable("ctags") == 0 then
		vim.notify("ctags is unavailable; showing LSP workspace symbols", vim.log.levels.INFO)
		require("telescope.builtin").lsp_workspace_symbols()
		return
	end
	require("telescope.builtin").tags({ cwd = git_root() or vim.uv.cwd() })
end, { desc = "Project Tags" })

------------------------------------------
-- Telescope - 高级功能
------------------------------------------

-- 带预览的文件搜索
map("n", "<leader>fP", function()
	require("telescope.builtin").find_files({ previewer = true })
end, { desc = "Find Files (With Preview)" })

-- 在当前目录下搜索
map("n", "<leader>f.", function()
	local directory = vim.fn.expand("%:p:h")
	require("telescope.builtin").find_files({ cwd = directory ~= "" and directory or vim.uv.cwd() })
end, { desc = "Find Files (Current Dir)" })

-- 在项目中搜索
map("n", "<leader>fp", function()
	require("telescope.builtin").find_files({ cwd = vim.fn.getcwd() })
end, { desc = "Find Files (Project)" })

-- 搜索特定文件类型
map("n", "<leader>fcpp", function()
	require("telescope.builtin").find_files({ cwd = vim.fn.getcwd(), find_command = { "rg", "--files", "--glob", "*.cpp" } })
end, { desc = "Find C++ Files" })

map("n", "<leader>fpy", function()
	require("telescope.builtin").find_files({ cwd = vim.fn.getcwd(), find_command = { "rg", "--files", "--glob", "*.py" } })
end, { desc = "Find Python Files" })

map("n", "<leader>flua", function()
	require("telescope.builtin").find_files({ cwd = vim.fn.getcwd(), find_command = { "rg", "--files", "--glob", "*.lua" } })
end, { desc = "Find Lua Files" })

------------------------------------------
-- Auto Save
------------------------------------------

map("n", "<leader>as", "<cmd>ASToggle<CR>", { desc = "Toggle Auto Save" })

------------------------------------------
-- Comment
------------------------------------------

map("n", "<leader>cc", function() require("Comment.api").toggle.linewise.current() end, { desc = "Toggle Comment" })
map("v", "<leader>cc", "<ESC><cmd>lua require('Comment.api').toggle.linewise(vim.fn.visualmode())<CR>",
	{ desc = "Toggle Comment (Visual)" })
map("n", "<leader>cb", function() require("Comment.api").toggle.blockwise() end, { desc = "Toggle Block Comment" })
map("v", "<leader>cb", function() require("Comment.api").toggle.blockwise(vim.fn.visualmode()) end,
	{ desc = "Toggle Block Comment (Visual)" })
map("n", "gc", function()
	return require("Comment.api").call("toggle.linewise", "g@")()
end, { expr = true, desc = "Comment Line Operator" })
map("n", "gcc", function()
	return require("Comment.api").call("toggle.linewise.current", "g@$")()
end, { expr = true, desc = "Comment Current Line" })
map("x", "gc", function()
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<ESC>", true, false, true), "nx", false)
	require("Comment.api").toggle.linewise(vim.fn.visualmode())
end, { desc = "Comment Line Visual" })
map("n", "gb", function()
	return require("Comment.api").call("toggle.blockwise", "g@")()
end, { expr = true, desc = "Comment Block Operator" })
map("n", "gbc", function()
	return require("Comment.api").call("toggle.blockwise.current", "g@$")()
end, { expr = true, desc = "Comment Current Block" })
map("x", "gb", function()
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<ESC>", true, false, true), "nx", false)
	require("Comment.api").toggle.blockwise(vim.fn.visualmode())
end, { desc = "Comment Block Visual" })
map("n", "gco", function() require("Comment.api").insert.linewise.below() end, { desc = "Comment Below" })
map("n", "gcO", function() require("Comment.api").insert.linewise.above() end, { desc = "Comment Above" })
map("n", "gcA", function() require("Comment.api").insert.linewise.eol() end, { desc = "Comment EOL" })

------------------------------------------
-- Terminal (Toggleterm)
------------------------------------------

map("n", "<C-\\>", "<cmd>ToggleTerm<CR>", { desc = "Toggle Terminal (Default)" })
map("n", "<leader>tt", "<cmd>ToggleTerm direction=horizontal<CR>", { desc = "Toggle Bottom Terminal" })
map("n", "<leader>tv", "<cmd>ToggleTerm direction=vertical<CR>", { desc = "Toggle Right Terminal" })
map("n", "<leader>tf", "<cmd>ToggleTerm direction=float<CR>", { desc = "Toggle Floating Terminal" })
map("n", "<leader>tg", function()
	if vim.fn.executable("lazygit") == 0 then
		vim.notify("lazygit is not installed; opening Telescope Git status", vim.log.levels.INFO)
		open_git_picker("git_status")
		return
	end
	vim.cmd("ToggleTerm cmd=lazygit direction=float hidden=true")
end, { desc = "Lazygit / Git Status" })
map("n", "<leader>tp", "<cmd>ToggleTerm cmd=python3 direction=float hidden=true<CR>", { desc = "Toggle Python REPL" })
map("n", "<leader>tn", "<cmd>ToggleTerm cmd=node direction=float hidden=true<CR>", { desc = "Toggle Node REPL" })
map("n", "<leader>tb", "<cmd>ToggleTerm direction=horizontal<CR>", { desc = "Toggle Build Terminal" })

------------------------------------------
-- Diagnostics (Trouble)
------------------------------------------

map("n", "<leader>xx", "<cmd>Trouble diagnostics toggle<CR>", { desc = "Diagnostics (Trouble)" })
map("n", "<leader>xd", "<cmd>Trouble diagnostics toggle filter.buf=0<CR>", { desc = "Document Diagnostics (Trouble)" })
map("n", "<leader>xw", "<cmd>Trouble diagnostics toggle<CR>", { desc = "Workspace Diagnostics (Trouble)" })
map("n", "<leader>xq", "<cmd>Trouble quickfix toggle<CR>", { desc = "Quickfix List (Trouble)" })
map("n", "<leader>xl", "<cmd>Trouble loclist toggle<CR>", { desc = "Location List (Trouble)" })
map("n", "<leader>xr", "<cmd>Trouble lsp toggle<CR>", { desc = "LSP References (Trouble)" })
map("n", "<leader>xD", "<cmd>Trouble lsp_definitions toggle<CR>", { desc = "LSP Definitions (Trouble)" })
map("n", "<leader>xt", "<cmd>Trouble lsp_type_definitions toggle<CR>", { desc = "LSP Type Definitions (Trouble)" })
map("n", "<leader>xi", "<cmd>Trouble lsp_implementations toggle<CR>", { desc = "LSP Implementations (Trouble)" })
map("n", "<leader>xs", "<cmd>Trouble symbols toggle<CR>", { desc = "Document Symbols (Trouble)" })
map("n", "<leader>xS", "<cmd>Trouble lsp_document_symbols toggle<CR>", { desc = "LSP Document Symbols (Trouble)" })
map("n", "<leader>xW", function()
	require("telescope.builtin").lsp_workspace_symbols()
end, { desc = "Workspace Symbols (Telescope)" })
map("n", "<leader>xg", function()
	open_git_picker("git_status")
end, { desc = "Git Status (Telescope)" })

------------------------------------------
-- DAP - Debugging
------------------------------------------

map("n", "<F5>", function() require("dap").continue() end, { desc = "Continue Debugging" })
map("n", "<F10>", function() require("dap").step_over() end, { desc = "Step Over" })
map("n", "<F11>", function() require("dap").step_into() end, { desc = "Step Into" })
map("n", "<F12>", function() require("dap").step_out() end, { desc = "Step Out" })
map("n", "<leader>b", function() require("dap").toggle_breakpoint() end, { desc = "Toggle Breakpoint" })
map("n", "<leader>B", function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end,
	{ desc = "Set Conditional Breakpoint" })
map("n", "<leader>dr", function() require("dap").repl.open() end, { desc = "Open REPL" })
map("n", "<leader>dL", function() require("dap").run_last() end, { desc = "Run Last Debug Config" })
map("n", "<leader>du", function() require("dapui").toggle() end, { desc = "Toggle DAP UI" })
map("n", "<leader>de", function() require("dapui").eval() end, { desc = "Evaluate Expression" })

	-- Leader-D prefix: stepping (no F-keys)
	map("n", "<leader>Dc", function() require("dap").continue() end, { desc = "Continue (DAP)" })
	map("n", "<leader>Ds", function() require("dap").step_over() end, { desc = "Step Over (DAP)" })
	map("n", "<leader>Di", function() require("dap").step_into() end, { desc = "Step Into (DAP)" })
	map("n", "<leader>Do", function() require("dap").step_out() end, { desc = "Step Out (DAP)" })
	map("n", "<leader>Dq", function() require("dap").terminate() end, { desc = "Terminate Session" })

	-- Breakpoints (shorter aliases)
	map("n", "<leader>db", function() require("dap").toggle_breakpoint() end, { desc = "Toggle Breakpoint" })
	map("n", "<leader>dB", function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end,
		{ desc = "Set Conditional Breakpoint" })

------------------------------------------
-- Gitsigns - Git Operations
------------------------------------------

map("n", "]c", function()
	if vim.wo.diff then return "]c" end
	vim.schedule(function() require("gitsigns").nav_hunk("next", { navigation_message = false }) end)
	return "<Ignore>"
end, { expr = true, desc = "Next Hunk" })

map("n", "[c", function()
	if vim.wo.diff then return "[c" end
	vim.schedule(function() require("gitsigns").nav_hunk("prev", { navigation_message = false }) end)
	return "<Ignore>"
end, { expr = true, desc = "Previous Hunk" })

map("n", "<leader>hs", function() require("gitsigns").stage_hunk() end, { desc = "Stage Hunk" })
map("v", "<leader>hs", function() require("gitsigns").stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end,
	{ desc = "Stage Hunk (Visual)" })
map("n", "<leader>hr", function() require("gitsigns").reset_hunk() end, { desc = "Reset Hunk" })
map("v", "<leader>hr", function() require("gitsigns").reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end,
	{ desc = "Reset Hunk (Visual)" })
map("n", "<leader>hS", function() require("gitsigns").stage_buffer() end, { desc = "Stage Buffer" })
map("n", "<leader>hR", function() require("gitsigns").reset_buffer() end, { desc = "Reset Buffer" })
map("n", "<leader>hu", function() require("gitsigns").stage_hunk() end, { desc = "Stage/Unstage Hunk" })
map("n", "<leader>hp", function() require("gitsigns").preview_hunk() end, { desc = "Preview Hunk" })
map("n", "<leader>hb", function() require("gitsigns").blame_line({ full = true }) end, { desc = "Blame Line (Full)" })
map("n", "<leader>hB", function() require("gitsigns").toggle_current_line_blame() end, { desc = "Toggle Line Blame" })
map("n", "<leader>hd", function() require("gitsigns").diffthis() end, { desc = "Diff This" })
map("n", "<leader>hD", function() require("gitsigns").diffthis("~") end, { desc = "Diff This ~" })
map("n", "<leader>ht", function() require("gitsigns").toggle_signs() end, { desc = "Toggle Signs" })
map("n", "<leader>hl", function() require("gitsigns").toggle_linehl() end, { desc = "Toggle Line Highlight" })
map("n", "<leader>hw", function() require("gitsigns").toggle_word_diff() end, { desc = "Toggle Word Diff" })
map("n", "<leader>hdl", function() require("gitsigns").reset_hunk() end, { desc = "Discard Hunk" })

------------------------------------------
-- Markdown
------------------------------------------

-- Render Markdown
map("n", "<leader>mr", function() vim.cmd("RenderMarkdown toggle") end, { desc = "Toggle Markdown Render" })
map("n", "<leader>mo", function() vim.cmd("RenderMarkdown enable") end, { desc = "Enable Markdown Render" })
map("n", "<leader>mf", function() vim.cmd("RenderMarkdown disable") end, { desc = "Disable Markdown Render" })

-- Table Mode
map("n", "<leader>mt", function() vim.cmd("TableModeToggle") end, { desc = "Toggle Table Mode" })
map("n", "<leader>ma", function() vim.cmd("TableModeRealign") end, { desc = "Align Table" })

-- Table of Contents
map("n", "<leader>mc", function() vim.cmd("GenTocGFM") end, { desc = "Generate TOC (GFM)" })
map("n", "<leader>mC", function() vim.cmd("GenTocRedcarpet") end, { desc = "Generate TOC (Redcarpet)" })

------------------------------------------
-- Search & Replace (Rip Substitute)
------------------------------------------

map("n", "<leader>sr", "<cmd>RipSubstitute<CR>", { desc = "Search & Replace (Project)" })
map("n", "<leader>sf", "<cmd>RipSubstitute<CR>", { desc = "Search & Replace (File)" })
map("n", "<leader>sw", "<cmd>RipSubstitute<CR>", { desc = "Search & Replace (Word)" })
map("v", "<leader>sw", "<cmd>RipSubstitute<CR>", { desc = "Search & Replace (Word)" })

------------------------------------------
-- Symbols Outline
------------------------------------------

map("n", "<leader>o", function() vim.cmd("SymbolsOutline") end, { desc = "Toggle Symbols Outline" })

------------------------------------------
-- Treesitter
------------------------------------------

-- Treesitter Context
map("n", "<leader>Tc", function() require("treesitter-context").toggle() end, { desc = "Toggle TS Context" })

-- Treesitter inspection
map("n", "<leader>Tp", function() vim.cmd("InspectTree") end, { desc = "Inspect Treesitter Tree" })
map("n", "<leader>Th", function() vim.cmd("Inspect") end, { desc = "Inspect Highlight Under Cursor" })

-- Rainbow Delimiters
map("n", "<leader>Tr", function() require("rainbow-delimiters").toggle(0) end, { desc = "Toggle Rainbow Delimiters" })

-- Neovim 0.12 native incremental selection
map({ "n", "x" }, "<C-Space>", function()
	vim.treesitter.select("parent")
end, { desc = "Select Parent Treesitter Node" })
map("x", "<C-BS>", function()
	vim.treesitter.select("child")
end, { desc = "Select Child Treesitter Node" })

------------------------------------------
-- UI
------------------------------------------

-- Bufferline
map("n", "<leader>bp", function() require("bufferline").pick() end, { desc = "Pick Buffer" })
map("n", "<leader>bn", function() require("bufferline").cycle(1) end, { desc = "Next Buffer" })
map("n", "<leader>bN", function() require("bufferline").cycle(-1) end, { desc = "Prev Buffer" })
map("n", "<leader>bd", function() vim.api.nvim_buf_delete(0, { force = true }) end, { desc = "Close Buffer" })
map("n", "<leader>bD", function() require("bufferline").close_in_direction("right") end, { desc = "Close Buffers to Right" })
map("n", "<leader>bo", function() require("bufferline").close_others() end, { desc = "Close Other Buffers" })
map("n", "<leader>bA", function()
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if vim.bo[bufnr].buflisted then
			pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
		end
	end
end, { desc = "Close All Buffers" })
map("n", "<leader>be", function() require("bufferline").close_with_pick() end, { desc = "Pick and Close Buffer" })
map("n", "<leader>bh", function() require("bufferline").move(-1) end, { desc = "Move Buffer Left" })
map("n", "<leader>bl", function() require("bufferline").move(1) end, { desc = "Move Buffer Right" })

-- Notifications
map("n", "<leader>ub", "<cmd>BinManualPick<CR>", { desc = "Binary Tools Manual" })
map("n", "<leader>uh", function() require("telescope").extensions.notify.notify() end, { desc = "Notification History" })
map("n", "<leader>ud", function() require("notify").dismiss({ silent = true, pending = true }) end,
	{ desc = "Dismiss Notifications" })

-- Code Minimap
map("n", "<leader>um", function() require("codewindow").toggle_minimap() end, { desc = "Toggle Minimap" })
map("n", "<leader>uM", function() require("codewindow").open_minimap() end, { desc = "Open Minimap" })
map("n", "<leader>uc", function() require("codewindow").close_minimap() end, { desc = "Close Minimap" })
map("n", "<leader>uB", function() require("core.comment_bar").toggle() end,
	{ desc = "Toggle Comment Bar Guides" })

-- Zen Mode
map("n", "<leader>uz", function() vim.cmd("ZenMode") end, { desc = "Toggle Zen Mode" })
map("n", "<leader>uzt", function() vim.cmd("ZenMode 50") end, { desc = "Zen Mode (Terminal Size)" })
map("n", "<leader>uzf", function() vim.cmd("ZenMode 80") end, { desc = "Zen Mode (Full Width)" })

------------------------------------------
-- File Manager
------------------------------------------

map("n", "<leader>e", function()
	vim.cmd("NvimTreeToggle")
end, { desc = "Toggle NvimTree" })

map("n", "<leader>E", function()
	vim.cmd("NvimTreeFindFile")
end, { desc = "Find Current File in NvimTree" })

map("n", "<leader>ef", function()
	vim.cmd("NvimTreeFocus")
end, { desc = "Focus NvimTree" })

------------------------------------------
-- Documentation
------------------------------------------

map("n", "<leader>nf", function()
	require("neogen").generate({ type = "func" })
end, { silent = true, desc = "Neogen Function Docs" })

map("n", "<leader>nc", function()
	require("neogen").generate({ type = "class" })
end, { silent = true, desc = "Neogen Class Docs" })

map("n", "<leader>nt", function()
	require("neogen").generate({ type = "type" })
end, { silent = true, desc = "Neogen Type Docs" })

map("n", "<leader>nF", function()
	require("neogen").generate({ type = "file" })
end, { silent = true, desc = "Neogen File Docs" })

------------------------------------------
-- Move Text
------------------------------------------

map("n", "<A-j>", "<Plug>MoveLineDown", { desc = "Move line down" })
map("n", "<A-k>", "<Plug>MoveLineUp", { desc = "Move line up" })
map("v", "<A-j>", "<Plug>MoveBlockDown", { desc = "Move block down" })
map("v", "<A-k>", "<Plug>MoveBlockUp", { desc = "Move block up" })
map({ "n", "v" }, "<A-h>", "<Plug>MoveCharLeft", { desc = "Move char left" })
map({ "n", "v" }, "<A-l>", "<Plug>MoveCharRight", { desc = "Move char right" })

------------------------------------------
-- Hex
------------------------------------------

map("n", "<leader>hx", "<cmd>HexToggle<CR>", { desc = "Toggle Hex Mode" })

------------------------------------------
-- Keymap Usage Stats
------------------------------------------

map("n", "<leader>fks", function()
	require("core.keymap_stats").show()
end, { desc = "Keymap Usage Stats" })

vim.api.nvim_create_user_command("KeymapStats", function()
	require("core.keymap_stats").show()
end, { desc = "Show keymap usage statistics" })

vim.api.nvim_create_user_command("KeymapStatsReset", function()
	require("core.keymap_stats").reset()
end, { desc = "Reset keymap usage statistics" })

return M
