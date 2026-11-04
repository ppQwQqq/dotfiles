-- Neovim 0.12: bundled runtime queries for c/lua/vim/query use
-- @operator captures and "operator:" field names that are no longer valid.
-- Patch TSHighlighter:get_query to intercept these gracefully.
do
	-- Restore @operator to hl_map (fixes capture: c, vim, query)
	pcall(function()
		local hl_map = require("vim.treesitter.highlighter").hl_map
		if hl_map and not hl_map.operator then
			hl_map.operator = "@operator"
		end
	end)

	-- For lua: the "operator:" FIELD name is rejected by the 0.12 query parser.
	-- Read the system file, strip offending field names, inject the fixed query.
	local lua_query_fixed

	local h = require("vim.treesitter.highlighter")
	local orig = h.get_query

	h.get_query = function(self, lang)
		-- Lua: inject a patched query that drops "operator:" field names
		if lang == "lua" then
			if lua_query_fixed == nil then
				local f = io.open("/usr/share/nvim/runtime/queries/lua/highlights.scm")
				if f then
					lua_query_fixed = f:read("*a"):gsub("operator:", "")
					f:close()
				else
					lua_query_fixed = false
				end
			end
			if lua_query_fixed then
				if not self._queries then
					self._queries = {}
				end
				local parsed = vim.treesitter.query.parse("lua", lua_query_fixed)
				local wrapper = {
					_query = parsed,
					hl_cache = {},
					lang = lang,
				}
				function wrapper:query()
					return self._query
				end
				function wrapper:get_hl_from_capture(capture)
					if not self.hl_cache[capture] then
						local name = self._query.captures[capture]
						local id = 0
						if name and not vim.startswith(name, "_") then
							id = vim.api.nvim_get_hl_id_by_name("@" .. name .. "." .. self.lang)
						end
						self.hl_cache[capture] = id
					end
					return self.hl_cache[capture]
				end
				self._queries[lang] = wrapper
				return wrapper
			end
		end

		-- All other languages: use original, fall back to empty on failure
		local ok, result = pcall(orig, self, lang)
		if ok then
			return result
		end
		-- Build empty fallback
		if not self._queries then
			self._queries = {}
		end
		local fb = vim.treesitter.query.parse(lang, ";")
		local wrapper = {
			_query = fb,
			hl_cache = {},
			lang = lang,
		}
		function wrapper:query()
			return self._query
		end
		function wrapper:get_hl_from_capture(capture)
			if not self.hl_cache[capture] then
				local name = self._query.captures[capture]
				local id = 0
				if name and not vim.startswith(name, "_") then
					id = vim.api.nvim_get_hl_id_by_name("@" .. name .. "." .. self.lang)
				end
				self.hl_cache[capture] = id
			end
			return self.hl_cache[capture]
		end
		self._queries[lang] = wrapper
		return wrapper
	end
end

-- 全局 Inlay Hints 配置
vim.lsp.inlay_hint.enable(true)
vim.lsp.config("*", {
	inlay_hint = {
		enable = true,
	},
})

require("core.options")
require("core.keymap_stats").setup() -- must load before keymaps to patch vim.keymap.set
require("core.keymaps")
require("core.spell")
require("core.comment_bar").setup()
require("core.doxygen_hl").setup()
require("plugins.setup").setup()
