local excluded_filetypes = {
	"gitcommit",
	"gitrebase",
	"hg",
	"svn",
	"help",
	"man",
	"qf",
	"lazy",
	"mason",
	"notify",
	"noice",
	"NvimTree",
	"TelescopePrompt",
	"trouble",
	"toggleterm",
	"alpha",
	"dashboard",
	"neo-tree",
}

vim.filetype.add({
	extension = {
		S = "asm",
		asm = "asm",
		inc = "asm",
		mlir = "mlir",
		nasm = "nasm",
		s = "asm",
		td = "tablegen",
	},
})

local excluded_buftypes = {
	"help",
	"nofile",
	"nowrite",
	"prompt",
	"quickfix",
	"terminal",
}

local excluded_dirs = {
	".git",
	".cache",
	".mypy_cache",
	".pytest_cache",
	".ruff_cache",
	".stack-work",
	".venv",
	"node_modules",
	"venv",
	"build",
	"CMakeFiles",
	"dist",
	"dist-newstyle",
	"__pycache__",
}

local function contains(list, value)
	return vim.tbl_contains(list, value)
end

local function is_in_excluded_dir(path)
	if path == "" then
		return false
	end

	local normalized = vim.fs.normalize(path)
	for _, dir in ipairs(excluded_dirs) do
		if normalized:find("/" .. dir .. "/", 1, true) then
			return true
		end
	end

	return false
end

local function should_auto_save(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return false
	end

	local name = vim.api.nvim_buf_get_name(buf)
	if name == "" then
		return false
	end

	if vim.bo[buf].readonly then
		return false
	end

	if contains(excluded_buftypes, vim.bo[buf].buftype) then
		return false
	end

	if contains(excluded_filetypes, vim.bo[buf].filetype) then
		return false
	end

	return not is_in_excluded_dir(name)
end

return {
	-- 自动缩进检测
	{
		"nmac427/guess-indent.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			auto_cmd = true,
			override_editorconfig = false,
			filetype_exclude = excluded_filetypes,
			buftype_exclude = excluded_buftypes,
		},
	},

	-- 自动保存
	{
		"okuuva/auto-save.nvim",
		cmd = "ASToggle",
		event = { "BufReadPost", "BufNewFile" },
		config = function()
			require("auto-save").setup({
				enabled = true,
				trigger_events = {
					immediate_save = { "BufLeave", "FocusLost", "QuitPre", "VimSuspend" },
					defer_save = { "InsertLeave", "TextChanged" },
					cancel_deferred_save = { "InsertEnter" },
				},
				condition = should_auto_save,
				write_all_buffers = false,
				debounce_delay = 1000,
				noautocmd = false,
				lockmarks = true,
				debug = false,
			})

			vim.api.nvim_create_autocmd("User", {
				pattern = { "AutoSaveEnable", "AutoSaveDisable" },
				group = vim.api.nvim_create_augroup("AutoSaveNotify", { clear = true }),
				callback = function(event)
					if event.match == "AutoSaveEnable" then
						vim.notify("Auto-Save: ON", vim.log.levels.INFO)
					elseif event.match == "AutoSaveDisable" then
						vim.notify("Auto-Save: OFF", vim.log.levels.WARN)
					end
				end,
			})
		end,
	},
}
