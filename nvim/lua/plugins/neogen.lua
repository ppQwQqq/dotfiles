return {
	{
		"danymat/neogen",
		dependencies = "nvim-treesitter/nvim-treesitter",
		config = function()
			local neogen = require("neogen")

			neogen.setup({
				enabled = true,
				input_after_comment = true,
				snippet_engine = "luasnip",
				languages = {
					cpp = {
						template = {
							annotation_convention = "doxygen",
						},
					},
					c = {
						template = {
							annotation_convention = "doxygen",
						},
					},
					cuda = require("neogen.configurations.cpp"),
					cu = require("neogen.configurations.cpp"),
					hpp = require("neogen.configurations.cpp"),
					hxx = require("neogen.configurations.cpp"),
					python = {
						template = {
							annotation_convention = "google",
						},
					},
					lua = {
						template = {
							annotation_convention = "ldoc",
						},
					},
				},
			})
		end,
	},
}
