local function mason_bin(name)
	return vim.fn.stdpath("data") .. "/mason/bin/" .. name
end

local function exepath(name)
	local path = vim.fn.exepath(name)
	if path ~= "" then
		return path
	end

	local mason_path = mason_bin(name)
	if vim.uv.fs_stat(mason_path) then
		return mason_path
	end

	return name
end

local function executable(name)
	return vim.fn.executable(name) == 1 or vim.uv.fs_stat(mason_bin(name)) ~= nil
end

local function root_pattern(markers, start)
	start = start and start ~= "" and start or vim.uv.cwd()
	local found = vim.fs.find(markers, { path = start, upward = true, limit = 1 })[1]
	if found then
		return vim.fs.dirname(found)
	end

	local stat = vim.uv.fs_stat(start)
	if stat and stat.type == "directory" then
		return start
	end

	return vim.fs.dirname(start) or vim.uv.cwd()
end

local function project_python(root)
	local candidates = {}
	if root and root ~= "" then
		vim.list_extend(candidates, {
			root .. "/.venv/bin/python",
			root .. "/venv/bin/python",
		})
	end

	if vim.env.VIRTUAL_ENV and vim.env.VIRTUAL_ENV ~= "" then
		table.insert(candidates, vim.env.VIRTUAL_ENV .. "/bin/python")
	end

	if vim.env.CONDA_PREFIX and vim.env.CONDA_PREFIX ~= "" then
		table.insert(candidates, vim.env.CONDA_PREFIX .. "/bin/python")
	end

	for _, candidate in ipairs(candidates) do
		if vim.uv.fs_stat(candidate) then
			return candidate
		end
	end

	return exepath("python3") ~= "python3" and exepath("python3") or exepath("python")
end

local function run_job(cmd, cwd)
	local result = vim.system(cmd, { cwd = cwd, text = true }):wait()
	return result.code == 0, table.concat(vim.tbl_filter(function(s)
		return s and s ~= ""
	end, { result.stdout, result.stderr }), "\n")
end

-- Compact one-line summary from formatter output (ruff/black styles)
local function compact_formatter_error(output)
	local msg = output:match("invalid%-syntax:%s*([^\n]+)")
		or output:match("^error:%s*([^\n]+)")
		or output:match("([^\n]*ParseError[^\n]*)")
	local loc = output:match("%-%->%s*(%S+:%d+:%d+)") or output:match("Cannot parse:%s*(%d+:%d+)")
	local summary
	if loc and msg then
		summary = ("syntax error at %s: %s"):format(loc, msg)
	elseif loc then
		summary = ("parse error at %s"):format(loc)
	elseif msg then
		summary = msg
	else
		summary = (output:gsub("\n", " "):gsub("%s+", " "):gsub("^%s", ""))
	end
	if #summary > 100 then
		summary = summary:sub(1, 97) .. "..."
	end
	return summary
end

-- View full output of the last failed format: :PythonFormatLog
local last_format_log = nil

local function format_python_buffer()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" then
		vim.notify("Python formatter requires a file-backed buffer", vim.log.levels.WARN)
		return
	end

	if vim.bo.modified then
		vim.cmd.write()
	end

	local root = root_pattern({
		"pyproject.toml",
		"ruff.toml",
		".ruff.toml",
		"setup.py",
		"setup.cfg",
		"requirements.txt",
		"Pipfile",
		"pyrightconfig.json",
		".git",
	}, file)

	local python = project_python(root)
	local pipelines = {}
	if executable("ruff") then
		table.insert(pipelines, {
			name = "ruff",
			cmds = {
				{ exepath("ruff"), "check", "--fix", "--select", "I", "--", file },
				{ exepath("ruff"), "format", "--", file },
			},
		})
	end

	table.insert(pipelines, {
		name = "python -m ruff",
		cmds = {
			{ python, "-m", "ruff", "check", "--fix", "--select", "I", "--", file },
			{ python, "-m", "ruff", "format", "--", file },
		},
	})

	if executable("isort") or executable("black") then
		local steps = {}
		if executable("isort") then
			table.insert(steps, { exepath("isort"), file })
		end
		if executable("black") then
			table.insert(steps, { exepath("black"), file })
		end
		table.insert(pipelines, {
			name = "black/isort",
			cmds = steps,
		})
	end

	table.insert(pipelines, {
		name = "python -m black",
		cmds = {
			{ python, "-m", "black", file },
		},
	})

	local failures = {}
	local full_log = {}
	local syntax_error = nil
	for _, pipeline in ipairs(pipelines) do
		local failed = false
		for _, cmd in ipairs(pipeline.cmds) do
			local ok, output = run_job(cmd, root)
			if not ok then
				failed = true
				table.insert(failures, ("%s: %s"):format(pipeline.name, compact_formatter_error(output)))
				table.insert(full_log, ("===== %s =====\n%s"):format(pipeline.name, output))
				-- Syntax errors fail every formatter; stop after the first pipeline
				if output:find("invalid%-syntax") or output:find("Cannot parse") or output:find("ParseError") then
					syntax_error = compact_formatter_error(output)
				end
				break
			end
		end
		if not failed then
			local view = vim.fn.winsaveview()
			vim.cmd.edit()
			vim.fn.winrestview(view)
			vim.notify("Formatted Python buffer with " .. pipeline.name, vim.log.levels.INFO)
			return
		end
		if syntax_error then
			break
		end
	end

	last_format_log = table.concat(full_log, "\n\n")
	vim.notify(
		syntax_error
				and ("Python format skipped — file has a syntax error:\n" .. syntax_error .. "\n(:PythonFormatLog for details)")
			or ("No Python formatter succeeded. Install ruff, or black + isort.\n"
				.. table.concat(failures, "\n")
				.. "\n(:PythonFormatLog for details)"),
		vim.log.levels.WARN
	)
end

local function open_format_log()
	if not last_format_log or last_format_log == "" then
		vim.notify("No recent format log", vim.log.levels.INFO)
		return
	end

	local bufnr = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.split(last_format_log, "\n"))
	vim.api.nvim_buf_set_name(bufnr, "python-format-log")
	vim.bo[bufnr].buftype = "nofile"
	vim.bo[bufnr].bufhidden = "wipe"
	vim.bo[bufnr].modifiable = false
	vim.cmd("split")
	vim.api.nvim_win_set_buf(0, bufnr)
end

return {
	{
		"neovim/nvim-lspconfig",
		dependencies = {
			{
				"williamboman/mason.nvim",
				build = ":MasonUpdate",
				config = function()
					require("mason").setup({
						PATH = "prepend",
						ui = {
							icons = {
								package_installed = "✓",
								package_pending = "➜",
								package_uninstalled = "✗",
							},
						},
					})
				end,
			},
			{
				"williamboman/mason-lspconfig.nvim",
				config = false,
			},
			{ "j-hui/fidget.nvim", opts = {} },
			{ "folke/neodev.nvim", opts = {} },
			{ "hrsh7th/cmp-nvim-lsp" },
		},

		config = function()
			-- ==================== 文件类型关联 ====================
			-- .tpp 模板实现文件识别为 cpp，使 clice 自动 attach
			vim.filetype.add({
				extension = {
					tpp = "cpp",
				},
			})

			-- ==================== 诊断配置 ====================
			local diagnostic_signs = {
				Error = "",
				Warn = "",
				Info = "",
				Hint = "󰌵",
			}
			for type, icon in pairs(diagnostic_signs) do
				vim.fn.sign_define("DiagnosticSign" .. type, { text = icon, texthl = "DiagnosticSign" .. type })
			end

			vim.diagnostic.config({
				virtual_text = { source = "if_many", prefix = "●", spacing = 2 },
				signs = true,
				underline = true,
				update_in_insert = false,
				severity_sort = true,
				float = {
					source = "if_many",
					border = "rounded",
					header = "",
				},
			})

			vim.api.nvim_create_autocmd("CursorHold", {
				callback = function()
					if #vim.diagnostic.get(0, { lnum = vim.fn.line(".") - 1 }) > 0 then
						vim.diagnostic.open_float(nil, {
							scope = "line",
							source = "if_many",
							header = false,
							border = "rounded",
						})
					end
				end,
				desc = "Open diagnostic float on hold",
			})

			local function apply_lsp_highlights()
				vim.api.nvim_set_hl(0, "DiagnosticSignError", { fg = "#E06C75" })
				vim.api.nvim_set_hl(0, "DiagnosticSignWarn", { fg = "#E5C07B" })
				vim.api.nvim_set_hl(0, "DiagnosticSignInfo", { fg = "#61AFEF" })
				vim.api.nvim_set_hl(0, "DiagnosticSignHint", { fg = "#C678DD" })
				vim.api.nvim_set_hl(0, "LspInlayHint", { fg = "#6b7a8f", bg = "none", italic = true })
			end

			apply_lsp_highlights()
			vim.api.nvim_create_autocmd("ColorScheme", {
				callback = apply_lsp_highlights,
				desc = "Reapply LSP highlights",
			})

			-- ==================== LSP 能力 ====================
			local capabilities = vim.lsp.protocol.make_client_capabilities()
			local has_cmp, cmp_nvim_lsp = pcall(require, "cmp_nvim_lsp")
			if has_cmp then
				capabilities = cmp_nvim_lsp.default_capabilities(capabilities)
			end
			capabilities.textDocument.completion.editsNearCursor = true

			local function enable_inlay_hints(bufnr)
				if vim.lsp.inlay_hint then
					vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
				end
			end

			local function on_attach(client, bufnr)
				if client.name == "pyright" or client.name == "hls" then
					enable_inlay_hints(bufnr)
				end

				if client.name == "ruff" then
					client.server_capabilities.hoverProvider = false
				end
			end

			vim.lsp.config("clice", {
				capabilities = capabilities,
			})
			-- Keep nvim-lspconfig's on_attach, which registers Clice's commands.
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("CliceInlayHints", { clear = true }),
				callback = function(event)
					local client = vim.lsp.get_client_by_id(event.data.client_id)
					if client and client.name == "clice" then
						enable_inlay_hints(event.buf)
					end
				end,
			})

			vim.lsp.config("lua_ls", {
				capabilities = capabilities,
				on_attach = on_attach,
				settings = {
					Lua = {
						diagnostics = { globals = { "vim" } },
						workspace = { checkThirdParty = false },
					},
				},
			})

			vim.lsp.config("bashls", {
				capabilities = capabilities,
				on_attach = on_attach,
				filetypes = { "bash", "sh" },
			})

			vim.lsp.config("pyright", {
				capabilities = capabilities,
				on_attach = function(client, bufnr)
					on_attach(client, bufnr)
					local root = root_pattern({
						"pyrightconfig.json",
						"pyproject.toml",
						"setup.py",
						"setup.cfg",
						"requirements.txt",
						"Pipfile",
						".git",
					}, vim.api.nvim_buf_get_name(bufnr))
					local python = project_python(root)
					client.config.settings.python.pythonPath = python
					client.notify("workspace/didChangeConfiguration", { settings = client.config.settings })
				end,
				cmd = { exepath("pyright-langserver"), "--stdio" },
				filetypes = { "python" },
				single_file_support = true,
				root_dir = function(bufnr, on_dir)
					local fname = vim.api.nvim_buf_get_name(bufnr)
					local root = root_pattern({
						"pyrightconfig.json",
						"pyproject.toml",
						"setup.py",
						"setup.cfg",
						"requirements.txt",
						"Pipfile",
						".git",
					}, fname)
					on_dir(root)
				end,
				settings = {
					pyright = {
						disableOrganizeImports = false,
					},
					python = {
						pythonPath = project_python(vim.uv.cwd()),
						analysis = {
							autoImportCompletions = true,
							autoSearchPaths = true,
							diagnosticMode = "workspace",
							useLibraryCodeForTypes = true,
							typeCheckingMode = "basic",
							inlayHints = {
								variableTypes = true,
								functionReturnTypes = true,
								callArgumentNames = true,
								pytestParameters = true,
							},
						},
					},
				},
			})

			if executable("ruff") then
				vim.lsp.config("ruff", {
					capabilities = capabilities,
					on_attach = on_attach,
					cmd = { exepath("ruff"), "server" },
					filetypes = { "python" },
					init_options = {
						settings = {
							lineLength = 100,
							lint = {
								enable = true,
							},
							format = {
								preview = false,
							},
						},
					},
				})
			end

			local function detect_haskell_formatter()
				if executable("ormolu") then
					return "ormolu"
				end
				if executable("fourmolu") then
					return "fourmolu"
				end
				if executable("stylish-haskell") then
					return "stylish-haskell"
				end
				return "none"
			end

			local hls_bin = (function()
				local ghcup_path = vim.fn.expand("~/.ghcup/bin/haskell-language-server-wrapper")
				if vim.fn.executable(ghcup_path) == 1 then
					return ghcup_path
				end
				return exepath("haskell-language-server-wrapper")
			end)()

			vim.lsp.config("hls", {
				cmd = { hls_bin, "--lsp" },
				capabilities = capabilities,
				on_attach = on_attach,
				filetypes = { "haskell", "lhaskell", "cabal" },
				settings = {
					haskell = {
						formattingProvider = detect_haskell_formatter(),
						checkProject = true,
						checkParents = "CheckOnSave",
						maxCompletions = 80,
						plugin = {
							importLens = { globalOn = true },
							eval = { globalOn = true },
							qualifyImportedNames = { globalOn = true },
							tactics = { globalOn = true },
							hlint = { globalOn = true },
							ormolu = { globalOn = true },
							fourmolu = { globalOn = true },
							["stylish-haskell"] = { globalOn = true },
						},
					},
				},
			})

			vim.lsp.config("neocmake", {
				capabilities = capabilities,
				on_attach = on_attach,
				cmd = { exepath("neocmakelsp"), "stdio" },
				filetypes = { "cmake" },
				init_options = {
					isNeovim = true,
					compileCommands = "build",
				},
			})

			if executable("asm-lsp") then
				vim.lsp.config("asm_lsp", {
					capabilities = capabilities,
					on_attach = on_attach,
					cmd = { exepath("asm-lsp") },
					filetypes = { "asm", "assembly", "gas", "masm", "nasm", "vmasm" },
					root_markers = {
						".asm-lsp.toml",
						"compile_flags.txt",
						"compile_commands.json",
						"CMakeLists.txt",
						"Makefile",
						"makefile",
						".git",
					},
					single_file_support = true,
				})
			end

			if executable("mlir-lsp-server") then
				vim.lsp.config("mlir_lsp_server", {
					capabilities = capabilities,
					on_attach = on_attach,
					cmd = { exepath("mlir-lsp-server") },
					filetypes = { "mlir" },
					root_markers = {
						"compile_commands.json",
						"CMakeLists.txt",
						"WORKSPACE",
						"MODULE.bazel",
						".git",
					},
					single_file_support = true,
				})
			end

			if executable("tblgen-lsp-server") then
				vim.lsp.config("tblgen_lsp_server", {
					capabilities = capabilities,
					on_attach = on_attach,
					cmd = { exepath("tblgen-lsp-server") },
					filetypes = { "tablegen" },
					root_markers = {
						"compile_commands.json",
						"CMakeLists.txt",
						"WORKSPACE",
						"MODULE.bazel",
						".git",
					},
					single_file_support = true,
				})
			end

			vim.lsp.config("marksman", {
				capabilities = capabilities,
				on_attach = on_attach,
				filetypes = { "markdown", "markdown.mdx" },
			})

			vim.lsp.config("typos_lsp", {
				capabilities = capabilities,
				on_attach = on_attach,
				cmd = { exepath("typos-lsp") },
				filetypes = {
					"c",
					"cpp",
					"cuda",
					"python",
					"bash",
					"sh",
					"asm",
					"assembly",
					"gas",
					"masm",
					"nasm",
					"vmasm",
					"haskell",
					"lhaskell",
					"cabal",
					"cmake",
					"mlir",
					"tablegen",
					"make",
					"markdown",
					"markdown.mdx",
					"text",
					"gitcommit",
				},
				root_markers = {
					"typos.toml",
					"_typos.toml",
					".typos.toml",
					"pyproject.toml",
					"Cargo.toml",
					"CMakeLists.txt",
					".git",
				},
				single_file_support = true,
			})

			vim.lsp.config("harper_ls", {
				capabilities = capabilities,
				on_attach = on_attach,
				cmd = { exepath("harper-ls"), "--stdio" },
				filetypes = {
					"markdown",
					"markdown.mdx",
					"text",
					"gitcommit",
				},
				root_markers = { ".harper-dictionary.txt", ".git" },
				settings = {
					["harper-ls"] = {
						linters = {
							SentenceCapitalization = false,
							SpellCheck = true,
							SpelledNumbers = false,
						},
					},
				},
			})

			require("mason-lspconfig").setup({
				ensure_installed = {
					"clice",
					"lua_ls",
					"bashls",
					"pyright",
					"neocmake",
					"marksman",
					"typos_lsp",
					"harper_ls",
				},
				automatic_enable = false,
			})

			local servers = {
				"clice",
				"lua_ls",
				"bashls",
				"pyright",
				"hls",
				"neocmake",
				"marksman",
				"typos_lsp",
				"harper_ls",
			}
			if executable("ruff") then
				table.insert(servers, "ruff")
			end
			if executable("asm-lsp") then
				table.insert(servers, "asm_lsp")
			end
			if executable("mlir-lsp-server") then
				table.insert(servers, "mlir_lsp_server")
			end
			if executable("tblgen-lsp-server") then
				table.insert(servers, "tblgen_lsp_server")
			end
			vim.lsp.enable(servers)

			-- ==================== 便捷命令/格式化 ====================
			vim.api.nvim_create_user_command("PythonFormat", format_python_buffer, {
				desc = "Format Python with ruff, or black + isort",
			})

			vim.api.nvim_create_user_command("PythonFormatLog", open_format_log, {
				desc = "Show full output of the last Python format attempt",
			})

			vim.api.nvim_create_user_command("AsmLspInfo", function()
				if not executable("asm-lsp") then
					vim.notify("asm-lsp is not installed", vim.log.levels.WARN)
					return
				end

				local ok, output = run_job({ exepath("asm-lsp"), "info" }, vim.uv.cwd())
				vim.notify(
					output ~= "" and output or (ok and "asm-lsp is available" or "asm-lsp info failed"),
					ok and vim.log.levels.INFO or vim.log.levels.WARN
				)
			end, {
				desc = "Show asm-lsp information",
			})

			vim.api.nvim_create_user_command("AsmLspGenConfig", function()
				if not executable("asm-lsp") then
					vim.notify("asm-lsp is not installed", vim.log.levels.WARN)
					return
				end

				local root = root_pattern({
					".asm-lsp.toml",
					"compile_flags.txt",
					"compile_commands.json",
					"CMakeLists.txt",
					"Makefile",
					"makefile",
					".git",
				}, vim.api.nvim_buf_get_name(0))
				local ok, output = run_job({ exepath("asm-lsp"), "gen-config" }, root)
				vim.notify(
					output ~= "" and output
						or (ok and "Generated .asm-lsp.toml in " .. root or "asm-lsp gen-config failed"),
					ok and vim.log.levels.INFO or vim.log.levels.WARN
				)
			end, {
				desc = "Generate .asm-lsp.toml in the assembly project root",
			})
		end,
	},
}
