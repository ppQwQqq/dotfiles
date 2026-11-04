--- Compatibility shim for plugins that still reference the removed
--- `nvim-treesitter.ts_utils` module (e.g. codewindow.nvim).
---
--- nvim-treesitter ≥ 1.0 dropped this module; core Neovim APIs now
--- provide equivalent functionality.

local M = {}

--- Convert a treesitter (0-indexed) node range to a vim-friendly table
--- with 1-indexed row/col values.
---
---@param node_or_range table  either a TSNode or { start_row, start_col, end_row, end_col }
---@param buf          number buffer handle
---@return table range { start = { row, col }, ['end'] = { row, col } }
function M.get_vim_range(node_or_range, buf)
    local range

    if type(node_or_range) == "table" and #node_or_range == 4 then
        -- Already a {row1, col1, row2, col2} tuple
        range = node_or_range
    elseif type(node_or_range) == "userdata" then
        -- TSNode — extract via :range()
        local ok, r1, c1, r2, c2 = pcall(vim.treesitter.get_node_range, node_or_range)
        if ok then
            range = { r1, c1, r2, c2 }
        else
            range = { 0, 0, 0, 0 }
        end
    else
        range = { 0, 0, 0, 0 }
    end

    return {
        start = { range[1] + 1, range[2] },
        ["end"] = { range[3] + 1, range[4] },
    }
end

--- Get the root node of a treesitter parser for the given buffer.
---@param bufnr number
---@return TSNode|nil
function M.get_root_for_buffer(bufnr)
    local parser = vim.treesitter.get_parser(bufnr or 0)
    if parser then
        local trees = parser:parse()
        if trees and #trees > 0 then
            return trees[1]:root()
        end
    end
end

return M
