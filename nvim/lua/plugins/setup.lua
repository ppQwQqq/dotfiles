local bootstrap = {}

function bootstrap.setup()
	local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
	if not vim.loop.fs_stat(lazypath) then
		local clone_result = vim.fn.system({
			"git",
			"clone",
			"--filter=blob:none",
			"https://github.com/folke/lazy.nvim.git",
			"--branch=stable",
			lazypath,
		})

		if vim.v.shell_error ~= 0 then
			vim.notify("Failed to clone lazy.nvim:\n" .. clone_result, vim.log.levels.ERROR)
			return
		end
	end

	vim.opt.rtp:prepend(lazypath)

	local ok, lazy = pcall(require, "lazy")
	if not ok then
		vim.notify("Failed to load lazy.nvim", vim.log.levels.ERROR)
		return
	end

	lazy.setup("plugins", {
		install = { colorScheme = { "tokyonight" } },
		checker = { enabled = true },
	})
end

return setmetatable({}, {
	__index = bootstrap,
})
