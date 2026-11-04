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

local function clangd_threads()
	local detected = (vim.uv.available_parallelism and vim.uv.available_parallelism()) or 8
	local override = tonumber(vim.env.CLANGD_THREADS)
	if override and override > 0 then
		return math.floor(override)
	end

	-- 13980HX has plenty of cores, but clangd can crash from memory spikes when
	-- background indexing and C++/CUDA templates run with too much parallelism.
	return math.max(4, math.min(detected, 8))
end

local function clangd_bin()
	local candidates = {
		vim.env.CLANGD_BIN,
		"/usr/bin/clangd",
		"/usr/local/bin/clangd",
	}

	for _, candidate in ipairs(candidates) do
		if candidate and candidate ~= "" and vim.fn.executable(candidate) == 1 then
			return candidate
		end
	end

	return exepath("clangd")
end

local function cuda_fallback_flags()
	local flags = {}

	-- 检测 GPU 架构
	local sm_ok, sm_out = pcall(vim.fn.systemlist, {
		"nvidia-smi", "--query-gpu=compute_cap", "--format=csv,noheader",
	})
	if sm_ok and sm_out and #sm_out > 0 then
		local cap = vim.trim(sm_out[1])
		if cap ~= "" then
			-- "6.1" → "sm_61"
			table.insert(flags, "--cuda-gpu-arch=sm_" .. cap:gsub("%.", ""))
		end
	end

	-- 检测 CUDA 路径
	local cuda_paths = { "/opt/cuda", "/usr/local/cuda" }
	for _, p in ipairs(cuda_paths) do
		if vim.uv.fs_stat(p .. "/bin/nvcc") then
			table.insert(flags, "--cuda-path=" .. p)
			break
		end
	end

	return flags
end

local function clangd_command(threads)
	threads = threads or clangd_threads()
	return {
		clangd_bin(),
		"--offset-encoding=utf-16",
		"--background-index",
		"--background-index-priority=low",
		"--completion-style=detailed",
		"--function-arg-placeholders",
		"--header-insertion=never",
		"--pch-storage=disk",
		"--enable-config",
		"--limit-results=120",
		"--limit-references=800",
		("-j=%d"):format(threads),
		"--query-driver=/usr/bin/clang-*,/usr/bin/clang++,/usr/bin/gcc-*,/usr/bin/g++-*,/usr/bin/cc,/usr/bin/c++,/usr/bin/nvcc,/opt/cuda/bin/nvcc",
		"--malloc-trim",
	}
end

local clangd_reflection_notified = {}
local clangd_suppressed_diagnostic_uris = {}
local clangd_diagnostics_mode = vim.g.clangd_diagnostics_mode or "auto"

local function file_contains(path, needle, max_bytes)
	local stat = vim.uv.fs_stat(path)
	if not stat or stat.type ~= "file" then
		return false
	end

	local file = io.open(path, "rb")
	if not file then
		return false
	end

	local data = file:read(max_bytes or math.min(stat.size, 4 * 1024 * 1024)) or ""
	file:close()
	return data:find(needle, 1, true) ~= nil
end

local function clangd_buffer_reflection_target(client, bufnr)
	local file = vim.api.nvim_buf_get_name(bufnr)
	if file == "" then
		return false, nil
	end

	local root = client.config.root_dir or client.root_dir or root_pattern({
		".clangd",
		"compile_commands.json",
		"CMakeLists.txt",
		".git",
	}, file)

	local normalized = vim.fs.normalize(file)
	if normalized:find("/meta/", 1, true) or normalized:find("refl", 1, true) then
		return true, root
	end

	return false, root
end

local function clangd_should_suppress_diagnostics(client, bufnr)
	local override = vim.b[bufnr].clangd_diagnostics
	if override == "on" then
		return false, client.config.root_dir or client.root_dir
	elseif override == "off" then
		return true, client.config.root_dir or client.root_dir
	end

	if clangd_diagnostics_mode == "on" then
		return false, client.config.root_dir or client.root_dir
	elseif clangd_diagnostics_mode == "off" then
		return true, client.config.root_dir or client.root_dir
	end

	return clangd_buffer_reflection_target(client, bufnr)
end

local function clangd_clear_diagnostics(bufnr)
	for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, name = "clangd" })) do
		local namespace = vim.lsp.diagnostic.get_namespace(client.id)
		vim.diagnostic.reset(namespace, bufnr)
	end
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
			{ "p00f/clangd_extensions.nvim", ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" } },
		},

		config = function()
			-- ==================== 文件类型关联 ====================
			-- .tpp 模板实现文件识别为 cpp，使 clangd 自动 attach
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
			capabilities.offsetEncoding = { "utf-16" }

			local function enable_inlay_hints(bufnr)
				if vim.lsp.inlay_hint then
					vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
				end
			end

			local function on_attach(client, bufnr)
				if client.name == "clangd" then
					local suppress_diagnostics, root = clangd_should_suppress_diagnostics(client, bufnr)
					local uri = vim.uri_from_bufnr(bufnr)
					if suppress_diagnostics then
						clangd_suppressed_diagnostic_uris[uri] = true
						clangd_clear_diagnostics(bufnr)
						if vim.lsp.semantic_tokens then
							pcall(vim.lsp.semantic_tokens.stop, bufnr, client.id)
						end
						enable_inlay_hints(bufnr)

						local notice_key = root or vim.api.nvim_buf_get_name(bufnr)
						if notice_key ~= "" and not clangd_reflection_notified[notice_key] then
							clangd_reflection_notified[notice_key] = true
							vim.notify(
								"clangd: disabled diagnostics for GCC reflection target; inlay hints remain enabled",
								vim.log.levels.WARN
							)
						end
					else
						clangd_suppressed_diagnostic_uris[uri] = nil
						enable_inlay_hints(bufnr)
					end
				elseif client.name == "pyright" or client.name == "hls" then
					enable_inlay_hints(bufnr)
				end

				if client.name == "ruff" then
					client.server_capabilities.hoverProvider = false
				end
			end

			local clangd_config = {
				capabilities = vim.tbl_deep_extend("force", {}, capabilities, {
					offsetEncoding = { "utf-16" },
				}),
				on_attach = on_attach,
				handlers = {
					["textDocument/publishDiagnostics"] = function(err, result, ctx, config)
						if result and result.uri and clangd_suppressed_diagnostic_uris[result.uri] then
							result = vim.tbl_deep_extend("force", {}, result, { diagnostics = {} })
						end
						return vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx, config)
					end,
				},
				filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
				root_markers = {
					".clangd",
					".clang-tidy",
					".clang-format",
					"compile_commands.json",
					"compile_flags.txt",
					"CMakePresets.json",
					"CMakeLists.txt",
					"configure.ac",
					".git",
				},
				cmd = clangd_command(),
				init_options = {
					clangdFileStatus = true,
					usePlaceholders = true,
					completeUnimported = true,
					semanticHighlighting = true,
					fallbackFlags = (function()
						local flags = { "-std=c++23" }
						vim.list_extend(flags, cuda_fallback_flags())
						return flags
					end)(),
				},
				single_file_support = true,
			}

			local ok_clangd_ext, clangd_extensions = pcall(require, "clangd_extensions")
			if ok_clangd_ext then
				clangd_extensions.setup({
					server = clangd_config,
					extensions = {
						autoSetHints = false,
						inlay_hints = {
							inline = vim.fn.has("nvim-0.10") == 1,
							highlight = "LspInlayHint",
						},
						ast = {
							highlights = { detail = "Comment" },
						},
						symbol_info = { border = "rounded" },
						memory_usage = { border = "rounded" },
					},
				})
			end
			vim.lsp.config("clangd", clangd_config)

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
					"clangd",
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
				"clangd",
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

			local function refresh_clangd_diagnostics(bufnr)
				local bufs = bufnr and { bufnr } or vim.api.nvim_list_bufs()
				for _, buf in ipairs(bufs) do
					if vim.api.nvim_buf_is_valid(buf) then
						for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf, name = "clangd" })) do
							local suppress = clangd_should_suppress_diagnostics(client, buf)
							local uri = vim.uri_from_bufnr(buf)
							if suppress then
								clangd_suppressed_diagnostic_uris[uri] = true
								clangd_clear_diagnostics(buf)
							else
								clangd_suppressed_diagnostic_uris[uri] = nil
							end
						end
					end
				end
			end

			local function normalize_clangd_diagnostics_mode(mode, current)
				if mode == "" then
					return current or "auto"
				end
				if mode == "toggle" then
					return current == "off" and "on" or "off"
				end
				if mode == "auto" or mode == "on" or mode == "off" then
					return mode
				end
				return nil
			end

			vim.api.nvim_create_user_command("ClangdDiagnostics", function(opts)
				local mode = normalize_clangd_diagnostics_mode(opts.args, clangd_diagnostics_mode)
				if not mode then
					vim.notify("Usage: ClangdDiagnostics [auto|on|off|toggle]", vim.log.levels.ERROR)
					return
				end

				clangd_diagnostics_mode = mode
				vim.g.clangd_diagnostics_mode = mode
				refresh_clangd_diagnostics()
				vim.notify("clangd diagnostics mode: " .. mode, vim.log.levels.INFO)
			end, {
				desc = "Control clangd diagnostics globally",
				nargs = "?",
				complete = function()
					return { "auto", "on", "off", "toggle" }
				end,
			})

			vim.api.nvim_create_user_command("ClangdBufferDiagnostics", function(opts)
				local current = vim.b.clangd_diagnostics or "auto"
				local mode = normalize_clangd_diagnostics_mode(opts.args, current)
				if not mode then
					vim.notify("Usage: ClangdBufferDiagnostics [auto|on|off|toggle]", vim.log.levels.ERROR)
					return
				end

				vim.b.clangd_diagnostics = mode == "auto" and nil or mode
				refresh_clangd_diagnostics(0)
				vim.notify("buffer clangd diagnostics mode: " .. mode, vim.log.levels.INFO)
			end, {
				desc = "Control clangd diagnostics for the current buffer",
				nargs = "?",
				complete = function()
					return { "auto", "on", "off", "toggle" }
				end,
			})

			vim.api.nvim_create_user_command("ClangdRestartThreads", function(opts)
				local threads = tonumber(opts.args) or clangd_threads()
				for _, client in ipairs(vim.lsp.get_clients({ name = "clangd" })) do
					client:stop()
				end
				vim.lsp.config("clangd", vim.tbl_deep_extend("force", clangd_config, {
					cmd = clangd_command(threads),
				}))
				vim.defer_fn(function()
					vim.lsp.enable("clangd")
				end, 100)
				vim.notify("clangd restarted with -j=" .. tostring(threads), vim.log.levels.INFO)
			end, {
				desc = "Restart clangd with a stable thread count",
				nargs = "?",
				complete = function()
					return { "4", "6", "8", "12", "16" }
				end,
			})

			vim.api.nvim_create_user_command("ClangdShowStableCmd", function()
				vim.notify(table.concat(clangd_command(clangd_threads()), " "), vim.log.levels.INFO)
			end, {
				desc = "Show stable clangd command",
			})
		end,
	},
}
