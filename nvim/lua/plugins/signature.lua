return {
	"ray-x/lsp_signature.nvim",
	event = "InsertEnter",
	config = function()
		require("lsp_signature").setup({
			-- 禁用浮动窗口 (由 cmp 的 nvim_lsp_signature_help 源处理)
			floating_window = false,
			hint_inline = function()
				return false
			end,
			-- 触发配置
			always_trigger = false,
		})
	end,
}
