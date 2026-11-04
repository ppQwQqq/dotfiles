return {
    "atiladefreitas/dooing",
    config = function()
        require("dooing").setup({
            -- Timestamp settings
            timestamp = {
                enabled = true, -- Show relative timestamps (e.g., @5m ago, @2h ago)
            },

            -- Window settings
            window = {
                dimensions = {
                    width = 60,
                    height = 33,
                },
                border = 'rounded',  -- Border style
                position = 'center', -- Window position: 'right', 'left', 'top', 'bottom', 'center',
                -- 'top-right', 'top-left', 'bottom-right', 'bottom-left'
                padding = {
                    top = 1,
                    bottom = 2,
                    left = 2,
                    right = 2,
                },
            },

        })
    end,
}
