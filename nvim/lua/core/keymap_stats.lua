-- lua/core/keymap_stats.lua
-- Lightweight keymap usage statistics tracker.
-- Patches vim.keymap.set to automatically count <leader> keymap invocations.
-- Persists counts to a JSON file across sessions.

local M = {}

local data_file = vim.fn.stdpath("data") .. "/keymap_stats.json"
local save_timer = nil
local dirty = false

-- In-memory stats: { ["<leader>ff"] = 42, ... }
M.stats = {}

-- Descriptions (not persisted, rebuilt each session from keymap opts)
local descs = {}

-- ==================== Persistence ====================

local function save_now()
	if not dirty then
		return
	end
	local ok, encoded = pcall(vim.json.encode, M.stats)
	if not ok then
		return
	end
	local f = io.open(data_file, "w")
	if f then
		f:write(encoded)
		f:close()
		dirty = false
	end
end

local function schedule_save()
	dirty = true
	if save_timer then
		save_timer:stop()
	end
	save_timer = vim.defer_fn(function()
		save_now()
		save_timer = nil
	end, 5000)
end

local function load_stats()
	local f = io.open(data_file, "r")
	if not f then
		return
	end
	local content = f:read("*a")
	f:close()
	if not content or content == "" then
		return
	end
	local ok, decoded = pcall(vim.json.decode, content)
	if ok and type(decoded) == "table" then
		M.stats = decoded
	end
end

-- ==================== Core: patch vim.keymap.set ====================

-- Track already-wrapped functions (can't set fields on Lua functions)
local wrapped_set = setmetatable({}, { __mode = "k" })

local function is_leader_lhs(lhs)
	if type(lhs) ~= "string" then
		return false
	end
	return lhs:sub(1, 8) == "<leader>" or lhs:sub(1, 8) == "<Leader>"
end

local function patch_keymap_set()
	local original_set = vim.keymap.set

	vim.keymap.set = function(mode, lhs, rhs, opts)
		if is_leader_lhs(lhs) and type(rhs) == "function" and not wrapped_set[rhs] then
			local original_rhs = rhs
			local desc = (type(opts) == "table" and opts.desc) or ""
			descs[lhs] = desc

			local wrapped = function(...)
				M.stats[lhs] = (M.stats[lhs] or 0) + 1
				schedule_save()
				return original_rhs(...)
			end
			wrapped_set[original_rhs] = true
			return original_set(mode, lhs, wrapped, opts)
		end

		return original_set(mode, lhs, rhs, opts)
	end
end

-- ==================== Public API ====================

--- Sorted entries for display: { { keymap = ..., count = ..., desc = ... }, ... }
function M.entries()
	local entries = {}
	for keymap, count in pairs(M.stats) do
		table.insert(entries, {
			keymap = keymap,
			count = count,
			desc = descs[keymap] or "",
		})
	end

	table.sort(entries, function(a, b)
		return a.count > b.count
	end)

	return entries
end

--- Reset all stats
function M.reset()
	M.stats = {}
	dirty = true
	save_now()
	vim.notify("Keymap stats reset", vim.log.levels.INFO)
end

--- Open Telescope picker
function M.show()
	local ok_telescope, _ = pcall(require, "telescope")
	if not ok_telescope then
		vim.notify("Telescope not available", vim.log.levels.ERROR)
		return
	end

	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")

	local entries = M.entries()
	if #entries == 0 then
		vim.notify("No keymap usage data yet", vim.log.levels.INFO)
		return
	end

	pickers
		.new({}, {
			prompt_title = "Keymap Usage Stats",
			finder = finders.new_table({
				results = entries,
				entry_maker = function(entry)
					local display = string.format("%6d  %-20s  %s", entry.count, entry.keymap, entry.desc)
					return {
						value = entry,
						display = display,
						ordinal = entry.keymap .. " " .. entry.desc,
					}
				end,
			}),
			sorter = conf.generic_sorter({}),
			previewer = false,
			layout_config = {
				width = 0.65,
				height = 0.5,
			},
			attach_mappings = function(prompt_bufnr, map)
				actions.select_default:replace(function() end)
				-- <C-r> in insert mode to reset a single keymap's count
				map("i", "<C-r>", function()
					local selection = action_state.get_selected_entry()
					if selection then
						M.stats[selection.value.keymap] = nil
						dirty = true
						save_now()
						vim.notify("Reset count for " .. selection.value.keymap, vim.log.levels.INFO)
						actions.close(prompt_bufnr)
						M.show()
					end
				end)
				-- dd in normal mode to reset a single keymap's count
				map("n", "dd", function()
					local selection = action_state.get_selected_entry()
					if selection then
						M.stats[selection.value.keymap] = nil
						dirty = true
						save_now()
						vim.notify("Reset count for " .. selection.value.keymap, vim.log.levels.INFO)
						actions.close(prompt_bufnr)
						M.show()
					end
				end)
				return true
			end,
		})
		:find()
end

-- ==================== Setup ====================

function M.setup()
	load_stats()
	patch_keymap_set()

	-- Save on exit
	vim.api.nvim_create_autocmd("VimLeavePre", {
		callback = function()
			if save_timer then
				save_timer:stop()
				save_timer = nil
			end
			save_now()
		end,
		desc = "Persist keymap usage stats",
	})
end

return M
