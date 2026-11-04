return {
	{
		name = "binary-tools-manual",
		dir = vim.fn.stdpath("config"),
		lazy = false,
		config = function()
			require("tools.bin_manual").setup()
		end,
	},
}
