return {
	"nvim-tree/nvim-tree.lua",
	event = "VimEnter",
	cmd = { "NvimTreeToggle", "NvimTreeFocus", "NvimTreeFindFile", "NvimTreeCollapse", "NvimTreeRefresh" },
	dependencies = {
		"nvim-tree/nvim-web-devicons",
	},
	config = function()
		require("nvim-tree").setup({
			disable_netrw = true,
			hijack_netrw = true,
			sync_root_with_cwd = true,
			respect_buf_cwd = true,
			reload_on_bufenter = true,
			update_focused_file = {
				enable = true,
				update_root = true,
				ignore_list = { "help", "terminal" },
			},
			view = {
				width = {
					min = 30,
					max = 45,
				},
				side = "left",
				preserve_window_proportions = true,
				number = false,
				relativenumber = false,
			},
			renderer = {
				root_folder_label = ":~:s?$?/?",
				group_empty = true,
				highlight_git = true,
				highlight_diagnostics = true,
				indent_markers = {
					enable = true,
				},
				icons = {
					show = {
						git = true,
						folder = true,
						file = true,
						folder_arrow = true,
					},
				},
			},
			diagnostics = {
				enable = true,
				show_on_dirs = true,
			},
			git = {
				enable = true,
				ignore = false,
				timeout = 500,
			},
			filters = {
				dotfiles = false,
				git_ignored = false,
				custom = {
					"^.git$",
					"^node_modules$",
					"^%.cache$",
				},
			},
			actions = {
				open_file = {
					quit_on_open = true,
					resize_window = true,
				},
			},
			filesystem_watchers = {
				enable = true,
				debounce_delay = 50,
			},
			trash = {
				cmd = "trash",
				require_confirm = true,
			},
		})

		local argv0 = vim.fn.argv(0)
		if vim.fn.argc() == 1 and argv0 ~= "" and vim.fn.isdirectory(argv0) == 1 then
			vim.cmd.cd(vim.fn.fnameescape(argv0))
			vim.schedule(function()
				require("nvim-tree.api").tree.open()
			end)
		end
	end,
}
