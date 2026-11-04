local function exepath_or(command, fallback)
	local path = vim.fn.exepath(command)
	if path ~= "" then
		return path
	end
	return fallback or command
end

local function split_args(prompt)
	local args = vim.fn.input(prompt or "Args: ")
	return vim.split(args, " +", { trimempty = true })
end

local function python_path()
	local cwd = vim.fn.getcwd()
	local candidates = {
		cwd .. "/.venv/bin/python",
		vim.env.VIRTUAL_ENV and (vim.env.VIRTUAL_ENV .. "/bin/python") or nil,
		vim.env.CONDA_PREFIX and (vim.env.CONDA_PREFIX .. "/bin/python") or nil,
		exepath_or("python3", nil),
		exepath_or("python", nil),
	}

	for _, candidate in ipairs(candidates) do
		if candidate and candidate ~= "" and vim.uv.fs_stat(candidate) then
			return candidate
		end
	end

	return "python3"
end

local function setup_dap_ui(dap)
	local ok_dapui, dapui = pcall(require, "dapui")
	if ok_dapui then
		dapui.setup()
		dap.listeners.after.event_initialized["dapui_config"] = function()
			dapui.open()
		end
		dap.listeners.before.event_terminated["dapui_config"] = function()
			dapui.close()
		end
		dap.listeners.before.event_exited["dapui_config"] = function()
			dapui.close()
		end
	else
		vim.notify("nvim-dap-ui unavailable; DAP core remains enabled", vim.log.levels.WARN)
	end

	local ok_virtual_text, dap_virtual_text = pcall(require, "nvim-dap-virtual-text")
	if ok_virtual_text then
		dap_virtual_text.setup({
			enabled = true,
			enabled_commands = true,
			highlight_changed_variables = true,
			highlight_new_as_changed = false,
			show_stop_reason = true,
			commented = false,
			only_first_definition = true,
			all_references = false,
		})
	end
end

local function setup_dap_signs()
	local signs = {
		DapBreakpoint = { text = "●", texthl = "DiagnosticError" },
		DapBreakpointCondition = { text = "◆", texthl = "DiagnosticWarn" },
		DapBreakpointRejected = { text = "○", texthl = "DiagnosticError" },
		DapLogPoint = { text = "◆", texthl = "DiagnosticInfo" },
		DapStopped = { text = "▶", texthl = "DiagnosticHint" },
	}

	for name, opts in pairs(signs) do
		vim.fn.sign_define(name, opts)
	end
end

local function setup_codelldb(dap)
	dap.adapters.codelldb = {
		type = "server",
		port = "${port}",
		executable = {
			command = exepath_or("codelldb"),
			args = { "--port", "${port}" },
		},
	}

	local launch = {
		name = "LLDB: Launch executable",
		type = "codelldb",
		request = "launch",
		program = function()
			return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
		end,
		cwd = "${workspaceFolder}",
		stopOnEntry = false,
		args = {},
		console = "integratedTerminal",
	}

	local launch_with_args = vim.deepcopy(launch)
	launch_with_args.name = "LLDB: Launch executable with args"
	launch_with_args.args = function()
		return split_args("Program args: ")
	end

	local attach = {
		name = "LLDB: Attach to process",
		type = "codelldb",
		request = "attach",
		pid = require("dap.utils").pick_process,
		cwd = "${workspaceFolder}",
	}

	local stop_at_main = vim.deepcopy(launch)
	stop_at_main.name = "LLDB: Launch + stop at main"
	stop_at_main.stopOnEntry = true

	local stop_at_main_with_args = vim.deepcopy(launch_with_args)
	stop_at_main_with_args.name = "LLDB: Launch + stop at main (with args)"
	stop_at_main_with_args.stopOnEntry = true

	local configs = { launch, launch_with_args, stop_at_main, stop_at_main_with_args, attach }
	dap.configurations.c = configs
	dap.configurations.cpp = configs
	dap.configurations.cuda = configs
end

-- CUDA kernel debugging via cuda-gdb (only if CUDA toolkit is installed)
local function setup_cuda_gdb(dap)
	if vim.fn.executable("cuda-gdb") ~= 1 then
		return
	end

	dap.adapters.cuda_gdb = {
		type = "executable",
		command = exepath_or("cuda-gdb"),
		args = { "--interpreter=dap", "--quiet" },
	}

	local kernel_configs = {
		{
			name = "CUDA-GDB: Launch kernel",
			type = "cuda_gdb",
			request = "launch",
			program = function()
				return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
			end,
			cwd = "${workspaceFolder}",
			args = function()
				return split_args("Program args: ")
			end,
			stopAtBeginningOfMainSubprogram = false,
		},
	}

	-- Append kernel configs to the existing codelldb host configs
	local existing = dap.configurations.cuda or {}
	vim.list_extend(existing, kernel_configs)
	dap.configurations.cuda = existing
end

local function setup_python(dap)
	local adapter = exepath_or("debugpy-adapter", nil)
	if adapter and adapter ~= "" and vim.uv.fs_stat(adapter) then
		dap.adapters.python = {
			type = "executable",
			command = adapter,
		}
	else
		dap.adapters.python = {
			type = "executable",
			command = python_path(),
			args = { "-m", "debugpy.adapter" },
		}
	end

	dap.configurations.python = {
		{
			name = "Python: Launch file",
			type = "python",
			request = "launch",
			program = "${file}",
			pythonPath = python_path,
			console = "integratedTerminal",
			justMyCode = false,
		},
		{
			name = "Python: Launch file with args",
			type = "python",
			request = "launch",
			program = "${file}",
			args = function()
				return split_args("Python args: ")
			end,
			pythonPath = python_path,
			console = "integratedTerminal",
			justMyCode = false,
		},
		{
			name = "Python: Launch module",
			type = "python",
			request = "launch",
			module = function()
				return vim.fn.input("Module: ")
			end,
			args = function()
				return split_args("Module args: ")
			end,
			pythonPath = python_path,
			console = "integratedTerminal",
			justMyCode = false,
		},
		{
			name = "Python: Attach localhost",
			type = "python",
			request = "attach",
			connect = {
				host = "127.0.0.1",
				port = function()
					return tonumber(vim.fn.input("Port: ", "5678")) or 5678
				end,
			},
			justMyCode = false,
		},
	}
end

local function setup_haskell(dap)
	dap.adapters.haskell = {
		type = "executable",
		command = exepath_or("haskell-debug-adapter"),
		args = { "--hackage-version=0.0.33.0" },
	}

	local config = {
		type = "haskell",
		request = "launch",
		name = "Haskell: Debug file",
		workspace = "${workspaceFolder}",
		startup = "${file}",
		stopOnEntry = true,
		logFile = vim.fn.stdpath("data") .. "/haskell-dap.log",
		logLevel = "WARNING",
		ghciEnv = vim.empty_dict(),
		ghciPrompt = "ghci>",
		ghciInitialPrompt = ">",
		ghciCmd = "stack ghci --with-ghc="
			.. exepath_or("ghci-dap")
			.. " --test --no-load --no-build --main-is TARGET --ghci-options -fprint-evld-with-show --ghci-options -ignore-dot-ghci",
	}

	dap.configurations.haskell = { config }
	dap.configurations.lhaskell = { config }
	dap.configurations.cabal = { config }
end

local function setup_gdb(dap)
	dap.adapters.gdb = {
		type = "executable",
		command = exepath_or("gdb"),
		args = { "--interpreter=dap", "--quiet" },
	}

	local launch = {
		name = "GDB: Launch executable",
		type = "gdb",
		request = "launch",
		program = function()
			return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
		end,
		cwd = "${workspaceFolder}",
		args = function()
			return split_args("Program args: ")
		end,
		stopAtBeginningOfMainSubprogram = false,
	}

	local attach = {
		name = "GDB: Attach to process",
		type = "gdb",
		request = "attach",
		program = function()
			return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
		end,
		pid = require("dap.utils").pick_process,
		cwd = "${workspaceFolder}",
	}

	local stop_at_main = vim.deepcopy(launch)
	stop_at_main.name = "GDB: Launch + stop at main"
	stop_at_main.stopAtBeginningOfMainSubprogram = true

	local asm_configs = { vim.deepcopy(launch) }

	dap.configurations.asm = asm_configs
	dap.configurations.assembly = asm_configs
	dap.configurations.nasm = asm_configs

	-- C/C++: append GDB configs after codelldb (LLDB) ones so both are selectable
	local native_configs = { launch, stop_at_main, attach }
	for _, ft in ipairs({ "c", "cpp" }) do
		local existing = dap.configurations[ft] or {}
		vim.list_extend(existing, vim.deepcopy(native_configs))
		dap.configurations[ft] = existing
	end
end

local function setup_bash(dap)
	dap.adapters.bash = {
		type = "executable",
		command = exepath_or("bash-debug-adapter"),
	}

	local mason_root = vim.fn.stdpath("data") .. "/mason"
	local bashdb_dir = mason_root .. "/opt/bashdb"
	local configs = {
		{
			name = "Bash: Launch file",
			type = "bash",
			request = "launch",
			program = "${file}",
			cwd = "${fileDirname}",
			pathBashdb = bashdb_dir .. "/bashdb",
			pathBashdbLib = bashdb_dir,
			pathBash = exepath_or("bash"),
			pathCat = exepath_or("cat"),
			pathMkfifo = exepath_or("mkfifo"),
			pathPkill = exepath_or("pkill"),
			env = {},
			args = function()
				return split_args("Bash args: ")
			end,
			terminalKind = "integrated",
		},
	}

	dap.configurations.sh = configs
	dap.configurations.bash = configs
end

return {
	{
		"mfussenegger/nvim-dap",
		dependencies = {
			{ "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } },
			"theHamsta/nvim-dap-virtual-text",
		},
		config = function()
			local dap = require("dap")

			setup_dap_signs()
			setup_dap_ui(dap)
			setup_codelldb(dap)
			setup_cuda_gdb(dap)
			setup_python(dap)
			setup_haskell(dap)
			setup_gdb(dap)
			setup_bash(dap)
		end,
	},

	{
		"jay-babu/mason-nvim-dap.nvim",
		dependencies = { "williamboman/mason.nvim" },
		opts = {
			ensure_installed = {
				"codelldb",
				"python",
				"haskell",
				"bash",
			},
			automatic_installation = false,
		},
	},
}
