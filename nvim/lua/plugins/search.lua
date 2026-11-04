-- 搜索替换插件
return {
	{
		"chrisgrieser/nvim-rip-substitute",
		cmd = "RipSubstitute",
		opts = {
			popupWin = {
				border = "rounded",
			},
			keymaps = require("core.keymaps").get_rip_substitute_mappings(),
		},
	},
}
