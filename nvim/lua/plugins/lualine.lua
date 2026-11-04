-- lua/plugins/lualine.lua

-- =============================================================================
-- 项目信息解析（CMake + Git Tag）
-- =============================================================================
local project_cache = {
	cwd = nil,
	data = nil,
	timestamp = 0,
	ttl = 5000,
}

local function find_file(filename, max_depth)
	max_depth = max_depth or 5
	local cwd = vim.fn.getcwd()
	local current = cwd

	for _ = 1, max_depth do
		local path = current .. "/" .. filename
		if vim.loop.fs_stat(path) then
			return path
		end
		local parent = vim.fn.fnamemodify(current, ":h")
		if parent == current then
			break
		end
		current = parent
	end

	return nil
end

local function get_project_info()
	local current_cwd = vim.fn.getcwd()
	local now = vim.loop.now()

	if project_cache.cwd ~= current_cwd then
		project_cache.cwd = current_cwd
		project_cache.data = nil
		project_cache.timestamp = 0
	end

	if project_cache.data and (now - project_cache.timestamp) < project_cache.ttl then
		return project_cache.data
	end

	project_cache.timestamp = now
	project_cache.data = nil

	local info = {
		name = nil,
		version = nil,
		description = nil,
		source = nil,
		license = nil,
	}

	-- 1. CMake
	local cmake_cache_path = find_file("build/CMakeCache.txt")
	if cmake_cache_path then
		local file = io.open(cmake_cache_path, "r")
		if file then
			for line in file:lines() do
				if line:match("^CMAKE_PROJECT_NAME:") then
					info.name = line:match("=(.+)$")
					info.source = "CMake"
				end
				if info.name then
					local proj_name = info.name:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
					if line:match("^" .. proj_name .. "_VERSION:") then
						info.version = line:match("=(.+)$")
					end
				end
				if not info.version and line:match("^PROJECT_VERSION:") then
					info.version = line:match("=(.+)$")
				end
				if line:match("^PROJECT_DESCRIPTION:") then
					info.description = line:match("=(.+)$")
				end
			end
			file:close()
		end
	end

	-- 2. Git tag
	if not info.version then
		local handle = io.popen("git describe --tags --abbrev=0 2>/dev/null")
		if handle then
			local tag = handle:read("*l")
			handle:close()
			if tag then
				info.version = tag:gsub("^[vV]", ""):gsub("^-", "")
				info.source = info.source and (info.source .. "/git") or "git"
			end
		end
	end

	-- 3. 目录名
	if not info.name then
		info.name = vim.fn.fnamemodify(current_cwd, ":t")
		if info.name == "" then
			info.name = vim.fn.fnamemodify(current_cwd, ":h:t")
		end
		info.source = info.source or "dirname"
	end

	-- 4. 许可证
	local license_files = { "LICENSE", "LICENSE.txt", "LICENSE.md", "COPYING" }
	for _, lf in ipairs(license_files) do
		local lpath = find_file(lf)
		if lpath then
			local file = io.open(lpath, "r")
			if file then
				local first_line = file:read("*l")
				file:close()
				if first_line then
					info.license = first_line:match("[Ll][Ii][Cc][Ee][Nn][Ss][Ee]:?%s*(.+)") or lf
				end
			end
			break
		end
	end

	project_cache.data = info
	return info
end

-- =============================================================================
-- CMake 信息解析
-- =============================================================================
local cmake_cache = {
	cwd = nil,
	data = nil,
	timestamp = 0,
	ttl = 3000,
}

local function find_cmake_cache()
	local cwd = vim.fn.getcwd()
	local paths_to_check = {
		cwd .. "/build/CMakeCache.txt",
		cwd .. "/CMakeCache.txt",
	}

	local current_file = vim.fn.expand("%:p")
	if current_file and current_file ~= "" then
		local file_dir = vim.fn.fnamemodify(current_file, ":h")
		table.insert(paths_to_check, file_dir .. "/../build/CMakeCache.txt")
		table.insert(paths_to_check, file_dir .. "/build/CMakeCache.txt")
	end

	for _, path in ipairs(paths_to_check) do
		path = vim.fn.fnamemodify(path, ":p")
		if vim.loop.fs_stat(path) then
			return path
		end
	end

	return nil
end

local function get_cmake_build_info()
	local current_cwd = vim.fn.getcwd()
	local now = vim.loop.now()

	if cmake_cache.cwd ~= current_cwd then
		cmake_cache.cwd = current_cwd
		cmake_cache.data = nil
		cmake_cache.timestamp = 0
	end

	if cmake_cache.data and (now - cmake_cache.timestamp) < cmake_cache.ttl then
		return cmake_cache.data
	end

	cmake_cache.timestamp = now
	cmake_cache.data = nil

	local cache_path = find_cmake_cache()
	if not cache_path then
		return nil
	end

	local file = io.open(cache_path, "r")
	if not file then
		return nil
	end

	local info = {
		cmake_version = nil,
		project_name = nil,
		project_version = nil,
		cxx_compiler = nil,
		cxx_compiler_version = nil,
		c_compiler = nil,
		c_compiler_version = nil,
		nvcc_compiler = nil,
		nvcc_version = nil,
		build_type = nil,
		build_tool = nil,
		cuda_enabled = false,
		system_name = nil,
		system_processor = nil,
		target_triple = nil,
		library_arch = nil,
		cxx_standard = nil,
		c_standard = nil,
		sanitizers = {},
		lto_enabled = false,
		pgo_mode = nil,
		cuda_architectures = nil,
		cuda_rdc = nil,
		cuda_runtime = nil,
	}

	local lines = {}
	local collected_flags = {}
	for line in file:lines() do
		table.insert(lines, line)
	end
	file:close()

	for i, line in ipairs(lines) do
		if line:match("^CMAKE_CACHE_MAJOR_VERSION") then
			local major = line:match("=(%d+)")
			local minor, patch = nil, nil
			for j = i + 1, math.min(i + 10, #lines) do
				local next_line = lines[j]
				if next_line:match("^CMAKE_CACHE_MINOR_VERSION") then
					minor = next_line:match("=(%d+)")
				elseif next_line:match("^CMAKE_CACHE_PATCH_VERSION") then
					patch = next_line:match("=(%d+)")
				end
			end
			if major then
				info.cmake_version = minor and patch and (major .. "." .. minor .. "." .. patch)
					or minor and (major .. "." .. minor) or major
			end
		end

		if line:match("^CMAKE_PROJECT_NAME:") then
			info.project_name = line:match("=(.+)$")
		end

		if info.project_name then
			local proj_name = info.project_name:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
			if line:match("^" .. proj_name .. "_VERSION:") then
				info.project_version = line:match("=(.+)$")
			end
		end
		if not info.project_version and line:match("^PROJECT_VERSION:") then
			info.project_version = line:match("=(.+)$")
		end

		if line:match("^CMAKE_CXX_COMPILER:") then
			local compiler_path = line:match("=(.+)$")
			if compiler_path then
				info.cxx_compiler = compiler_path:match("g%+%+") and "GCC" or
					(compiler_path:match("clang%+%+") and "Clang" or "GCC")
			end
		end

		if line:match("^CMAKE_CXX_STANDARD:") then
			info.cxx_standard = line:match("=(%d+)")
		end

		if line:match("^CMAKE_C_STANDARD:") then
			info.c_standard = line:match("=(%d+)")
		end

		if line:match("^CMAKE_C_COMPILER:") then
			local compiler_path = line:match("=(.+)$")
			if compiler_path then
				info.c_compiler = compiler_path:match("gcc") and "GCC" or
					(compiler_path:match("clang") and "Clang" or "GCC")
			end
		end

		if line:match("^CMAKE_BUILD_TYPE:") then
			info.build_type = line:match("=(.+)$")
		end

		if line:match("^CMAKE_SYSTEM_NAME:") then
			info.system_name = line:match("=(.+)$")
		end
		if line:match("^CMAKE_SYSTEM_PROCESSOR:") then
			info.system_processor = line:match("=(.+)$")
		end

		if line:match("^CMAKE_CXX_COMPILER_TARGET:") then
			info.target_triple = line:match("=(.+)$")
		end
		if line:match("^CMAKE_LIBRARY_ARCHITECTURE:") then
			info.library_arch = line:match("=(.+)$")
		end

		if line:match("CMAKE_CUDA_COMPILER:") then
			info.nvcc_compiler = line:match("=(.+)$")
			info.cuda_enabled = true
		end

		if line:match("^CMAKE_CUDA_ARCHITECTURES:") then
			info.cuda_architectures = line:match("=(.+)$")
		end
		if line:match("^CMAKE_CUDA_SEPARABLE_COMPILATION:") then
			local value = line:match("=(.+)$")
			if value and value:upper() == "ON" then
				info.cuda_rdc = "on"
			elseif value and value:upper() == "OFF" then
				info.cuda_rdc = "off"
			end
		end
		if line:match("^CMAKE_CUDA_RUNTIME_LIBRARY:") then
			local value = line:match("=(.+)$")
			if value then
				local normalized = value:lower()
				if normalized:match("static") then
					info.cuda_runtime = "static"
				elseif normalized:match("shared") then
					info.cuda_runtime = "shared"
				end
			end
		end

		if line:match("^CMAKE_MAKE_PROGRAM:") then
			local make_program = line:match("=(.+)$")
			if make_program then
				info.build_tool = make_program:match("[Nn]inja") and "Ninja" or
					(make_program:match("[Mm]ake") and "Make" or make_program:match("/([^/]+)$") or make_program)
			end
		end

		if line:match("^CMAKE_C_FLAGS:") or line:match("^CMAKE_CXX_FLAGS:") or line:match("^CMAKE_CUDA_FLAGS:") then
			local flags = line:match("=(.+)$")
			if flags and flags ~= "" then
				table.insert(collected_flags, flags)
			end
		end
	end

	if not info.build_tool then
		for _, line in ipairs(lines) do
			if line:match("^CMAKE_GENERATOR:") then
				local generator = line:match("=(.+)$")
				if generator then
					info.build_tool = generator:match("[Nn]inja") and "Ninja" or
						(generator:match("[Mm]akefiles") and "Make" or nil)
				end
			end
		end
	end

	if info.cxx_compiler then
		local cmd = info.cxx_compiler == "GCC" and "g++ --version 2>/dev/null | head -n1"
			or info.cxx_compiler == "Clang" and "clang++ --version 2>/dev/null | head -n1"
		if cmd then
			local handle = io.popen(cmd)
			if handle then
				local result = handle:read("*l")
				handle:close()
				if result then
					info.cxx_compiler_version = result:match("[Vv]ersion%s+(%d+%.%d+%.?%d*)") or
						result:match("(%d+%.%d+%.?%d*)")
				end
			end
		end
	end

	if #collected_flags > 0 then
		local merged_flags = table.concat(collected_flags, " "):lower()
		local sanitizer_order = { "address", "undefined", "thread", "memory", "leak" }
		for _, name in ipairs(sanitizer_order) do
			if merged_flags:match("%-fsanitize=[^%s]*" .. name) then
				table.insert(info.sanitizers, name)
			end
		end

		info.lto_enabled = merged_flags:match("%-flto") ~= nil

		if merged_flags:match("%-fprofile%-generate") or merged_flags:match("%-fprofile%-instr%-generate") then
			info.pgo_mode = "gen"
		elseif merged_flags:match("%-fprofile%-use") or merged_flags:match("%-fprofile%-instr%-use") then
			info.pgo_mode = "use"
		end
	end

	if info.cuda_enabled and info.nvcc_compiler then
		local handle = io.popen('nvcc --version 2>/dev/null | grep "release"')
		if handle then
			local result = handle:read("*l")
			handle:close()
			if result then
				info.nvcc_version = result:match("V(%d+%.%d+%.?%d*)") or result:match("v(%d+%.%d+%.?%d*)")
			end
		end
	end

	cmake_cache.data = info
	return info
end

-- =============================================================================
-- Git 信息解析
-- =============================================================================
local git_cache = {
	cwd = nil,
	data = nil,
	timestamp = 0,
	ttl = 2000,
}

local function get_git_info()
	local current_cwd = vim.fn.getcwd()
	local now = vim.loop.now()

	if git_cache.cwd ~= current_cwd then
		git_cache.cwd = current_cwd
		git_cache.data = nil
		git_cache.timestamp = 0
	end

	if git_cache.data and (now - git_cache.timestamp) < git_cache.ttl then
		return git_cache.data
	end

	git_cache.timestamp = now

	local git_dir = vim.fn.finddir(".git", current_cwd .. ";")
	if git_dir == "" then
		git_cache.data = nil
		return nil
	end

	local info = {
		branch = nil,
		commit_short = nil,
		remote = nil,
		ahead = 0,
		behind = 0,
		changes = 0,
		staged = 0,
	}

	local handle = io.popen("git rev-parse --abbrev-ref HEAD 2>/dev/null")
	if handle then
		info.branch = handle:read("*l")
		handle:close()
	end

	handle = io.popen("git rev-parse --short HEAD 2>/dev/null")
	if handle then
		info.commit_short = handle:read("*l")
		handle:close()
	end

	handle = io.popen("git remote get-url origin 2>/dev/null")
	if handle then
		local url = handle:read("*l")
		handle:close()
		if url then
			info.remote = url:match("/([^/]+)%.git$") or url:match("/([^/]+)$")
		end
	end

	handle = io.popen("git rev-list --left-right --count @{upstream}...HEAD 2>/dev/null")
	if handle then
		local result = handle:read("*l")
		handle:close()
		if result then
			local ahead, behind = result:match("(%d+)%s+(%d+)")
			info.ahead = tonumber(ahead) or 0
			info.behind = tonumber(behind) or 0
		end
	end

	handle = io.popen("git status --porcelain 2>/dev/null")
	if handle then
		for line in handle:lines() do
			info.changes = info.changes + 1
			if line:match("^[AMR]") then
				info.staged = info.staged + 1
			end
		end
		handle:close()
	end

	git_cache.data = info
	return info
end

-- =============================================================================
-- 新增：系统监控
-- =============================================================================
local function get_system_info()
	local info = {
		cpu_usage = nil,
		memory_usage = nil,
		memory_percent = nil,
	}

	-- CPU 使用率 (Linux)
	local handle = io.popen("top -bn1 | grep 'Cpu(s)' 2>/dev/null")
	if handle then
		local result = handle:read("*l")
		handle:close()
		if result then
			info.cpu_usage = result:match("(%d+%.?%d*)%s*id")
			if info.cpu_usage then
				info.cpu_usage = 100 - tonumber(info.cpu_usage)
			end
		end
	end

	-- 内存使用 (Linux)
	handle = io.popen("free -m | grep 'Mem:' 2>/dev/null")
	if handle then
		local result = handle:read("*l")
		handle:close()
		if result then
			local total, used = result:match("Mem:%s+(%d+)%s+(%d+)")
			if total and used then
				info.memory_usage = tonumber(used) .. "MB/" .. math.floor(tonumber(total) / 1024) .. "GB"
				info.memory_percent = math.floor(tonumber(used) / tonumber(total) * 100)
			end
		end
	end

	return info
end

-- =============================================================================
-- 新增：编译数据库状态
-- =============================================================================
local function get_compile_commands_info()
	local path = find_file("compile_commands.json")
	if not path then
		return nil
	end

	local stat = vim.loop.fs_stat(path)
	if not stat then
		return nil
	end

	return {
		exists = true,
		path = path,
		size = stat.size,
		mtime = stat.mtime.sec,
	}
end

local compile_commands_cache = {
	path = nil,
	mtime = nil,
	content = nil,
}

local function load_compile_commands_content(info)
	if not info or not info.path then
		return nil
	end

	if compile_commands_cache.path == info.path and compile_commands_cache.mtime == info.mtime then
		return compile_commands_cache.content
	end

	local file = io.open(info.path, "r")
	if not file then
		return nil
	end

	local raw = file:read("*a")
	file:close()

	if not raw or raw == "" then
		return nil
	end

	local ok, decoded = pcall(vim.json.decode, raw)
	if not ok or type(decoded) ~= "table" then
		return nil
	end

	compile_commands_cache.path = info.path
	compile_commands_cache.mtime = info.mtime
	compile_commands_cache.content = decoded
	return decoded
end

local function extract_dialect_from_command(command)
	if not command or command == "" then
		return nil
	end

	local lang = command:match("%-std=([%w%+%-]+)")
	if lang then
		return lang
	end

	local xlang = command:match("%-x%s+([%w%+%-]+)")
	if xlang then
		return xlang
	end

	return nil
end

local function get_current_tu_dialect()
	local ft = vim.bo.filetype
	if ft ~= "c" and ft ~= "cpp" and ft ~= "cuda" then
		return nil
	end

	local cc_info = get_compile_commands_info()
	if not cc_info then
		return nil
	end

	local entries = load_compile_commands_content(cc_info)
	if type(entries) ~= "table" then
		return nil
	end

	local current_file = vim.fn.expand("%:p")
	if current_file == "" then
		return nil
	end
	local normalized = vim.fs.normalize(current_file)

	for _, entry in ipairs(entries) do
		if type(entry) == "table" and entry.file then
			local entry_file = vim.fs.normalize(vim.fn.fnamemodify(entry.file, ":p"))
			if entry_file == normalized then
				return extract_dialect_from_command(entry.command or table.concat(entry.arguments or {}, " "))
			end
		end
	end

	return nil
end

-- =============================================================================
-- 新增：代码结构分析
-- =============================================================================
local function get_code_structure()
	local filepath = vim.fn.expand("%:p")
	if filepath == "" or not vim.loop.fs_stat(filepath) then
		return nil
	end

	local file = io.open(filepath, "r")
	if not file then
		return nil
	end

	local stats = {
		functions = 0,
		classes = 0,
		includes = 0,
		lines = 0,
		todo_count = 0,
		fixme_count = 0,
	}

	local filetype = vim.bo.filetype
	local is_cpp = filetype == "cpp" or filetype == "c" or filetype == "hpp" or filetype == "h"

	for line in file:lines() do
		stats.lines = stats.lines + 1

		if is_cpp then
			-- 函数检测（简单启发式）
			if line:match("^[^/]*%(%s*[^)]*%s*%)%s*{") or line:match("^[^/]*%w+%s+%w+%s*%(") then
				if not line:match("^%s*if") and not line:match("^%s*while") and not line:match("^%s*for") then
					stats.functions = stats.functions + 1
				end
			end

			-- 类检测
			if line:match("^%s*(class|struct)%s+%w+") then
				stats.classes = stats.classes + 1
			end

			-- 头文件包含
			if line:match("^%s*#include") then
				stats.includes = stats.includes + 1
			end
		end

		-- TODO/FIXME
		if line:match("TODO") or line:match("todo") then
			stats.todo_count = stats.todo_count + 1
		end
		if line:match("FIXME") or line:match("fixme") or line:match("XXX") then
			stats.fixme_count = stats.fixme_count + 1
		end
	end

	file:close()
	return stats
end

-- =============================================================================
-- 新增：编辑时长追踪
-- =============================================================================
local edit_timer = {
	start_time = nil,
	files = {},
}

local function start_edit_timer()
	local filepath = vim.fn.expand("%:p")
	if filepath == "" then
		return
	end

	if not edit_timer.start_time then
		edit_timer.start_time = os.time()
	end

	if not edit_timer.files[filepath] then
		edit_timer.files[filepath] = os.time()
	end
end

local function get_edit_time()
	local filepath = vim.fn.expand("%:p")
	if filepath == "" or not edit_timer.files[filepath] then
		return nil
	end

	local diff = os.time() - edit_timer.files[filepath]

	if diff < 60 then
		return diff .. "s"
	elseif diff < 3600 then
		return math.floor(diff / 60) .. "m"
	else
		return math.floor(diff / 3600) .. "h" .. math.floor((diff % 3600) / 60) .. "m"
	end
end

-- =============================================================================
-- 新增：LSP 健康状态
-- =============================================================================
local function get_lsp_health()
	local clients = vim.lsp.get_clients({ bufnr = 0 })
	if #clients == 0 then
		return nil
	end

	local health = {
		total = #clients,
		healthy = 0,
		names = {},
	}

	for _, client in ipairs(clients) do
		table.insert(health.names, client.name)
		-- 简单假设：活跃的客户端是健康的
		health.healthy = health.healthy + 1
	end

	return health
end

-- =============================================================================
-- 新增：模式指示器
-- =============================================================================
local function get_mode_indicators()
	local indicators = {}

	-- 粘贴模式
	if vim.o.paste then
		table.insert(indicators, "󰅌 PASTE")
	end

	-- 替换模式
	if vim.o.replace then
		table.insert(indicators, "󱍢 REPLACE")
	end

	-- 拼写检查
	if vim.wo.spell then
		table.insert(indicators, "󰓆 SPELL")
	end

	-- 只读
	if vim.bo.readonly then
		table.insert(indicators, "󰌾 RO")
	end

	return #indicators > 0 and table.concat(indicators, " ") or nil
end

-- =============================================================================
-- 新增：远程开发指示
-- =============================================================================
local function get_remote_info()
	local ssh_conn = os.getenv("SSH_CONNECTION")
	if ssh_conn then
		local handle = io.popen("who am i 2>/dev/null")
		if handle then
			local result = handle:read("*l")
			handle:close()
			if result then
				local host = result:match("%(([^)]+)%)")
				return { type = "SSH", host = host or "remote" }
			end
		end
		return { type = "SSH", host = "remote" }
	end

	-- WSL 检测
	local release = io.open("/proc/version", "r")
	if release then
		local content = release:read("*a")
		release:close()
		if content:match("Microsoft") then
			return { type = "WSL", host = "WSL" }
		end
	end

	return nil
end

-- =============================================================================
-- C/C++/CUDA 特性检测
-- =============================================================================
local cxx_feature_cache = {}

local function is_c_family_buffer()
	local ft = vim.bo.filetype
	return ft == "c" or ft == "cpp" or ft == "cuda"
end

local function get_cxx_buffer_features()
	if not is_c_family_buffer() then
		return nil
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local changedtick = vim.api.nvim_buf_get_changedtick(bufnr)
	local cached = cxx_feature_cache[bufnr]
	if cached and cached.changedtick == changedtick then
		return cached.data
	end

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local features = {
		has_module = false,
		has_concepts = false,
		has_coroutines = false,
		has_ranges = false,
		has_format = false,
		has_cuda_keywords = false,
	}

	for _, line in ipairs(lines) do
		if not features.has_module and
			(line:match("^%s*export%s+module%s+") or line:match("^%s*module%s+[%w_%.:]+%s*;") or line:match('^%s*import%s+[%w_%.:<>\"]')) then
			features.has_module = true
		end

		if not features.has_concepts and
			(line:match("%f[%a]concept%f[%A]") or line:match("%f[%a]requires%f[%A]")) then
			features.has_concepts = true
		end

		if not features.has_coroutines and
			(line:match("%f[%a]co_await%f[%A]") or line:match("%f[%a]co_yield%f[%A]") or line:match("%f[%a]co_return%f[%A]")) then
			features.has_coroutines = true
		end

		if not features.has_ranges and (line:match("std::ranges::") or line:match("#include%s*<ranges>")) then
			features.has_ranges = true
		end

		if not features.has_format and (line:match("std::format%s*%(") or line:match("#include%s*<format>")) then
			features.has_format = true
		end

		if not features.has_cuda_keywords and
			(line:match("__global__") or line:match("__device__") or line:match("__host__") or line:match("__shared__") or line:match("<<<")) then
			features.has_cuda_keywords = true
		end
	end

	cxx_feature_cache[bufnr] = {
		changedtick = changedtick,
		data = features,
	}

	return features
end

local function cxx_context_component()
	if not is_c_family_buffer() then
		return ""
	end

	local ft = vim.bo.filetype
	local cmake = get_cmake_build_info()
	local features = get_cxx_buffer_features()
	local tu_dialect = get_current_tu_dialect()
	local parts = {}

	if tu_dialect then
		if ft == "c" then
			table.insert(parts, " " .. tu_dialect)
		else
			table.insert(parts, " " .. tu_dialect)
		end
	elseif ft == "c" then
		if cmake and cmake.c_standard then
			table.insert(parts, " C" .. cmake.c_standard)
		else
			table.insert(parts, " C")
		end
	else
		if cmake and cmake.cxx_standard then
			table.insert(parts, " C++" .. cmake.cxx_standard)
		else
			table.insert(parts, " C++")
		end
	end

	if cmake and (cmake.target_triple or cmake.library_arch or cmake.system_processor) then
		local arch = cmake.target_triple or cmake.library_arch or cmake.system_processor
		table.insert(parts, "󰍹 " .. arch)
	end

	if cmake and cmake.sanitizers and #cmake.sanitizers > 0 then
		local short = { address = "ASan", undefined = "UBSan", thread = "TSan", memory = "MSan", leak = "LSan" }
		local labels = {}
		for _, s in ipairs(cmake.sanitizers) do
			table.insert(labels, short[s] or s)
		end
		table.insert(parts, " " .. table.concat(labels, ","))
	end

	if cmake and cmake.lto_enabled then
		table.insert(parts, "󰓾 LTO")
	end

	if cmake and cmake.pgo_mode then
		table.insert(parts, "󰙨 PGO-" .. cmake.pgo_mode)
	end

	if features and features.has_module then
		table.insert(parts, "󰆧 module")
	end
	if features and features.has_concepts then
		table.insert(parts, "󱓞 concept")
	end
	if features and features.has_coroutines then
		table.insert(parts, "󰛦 coro")
	end
	if features and features.has_ranges then
		table.insert(parts, "󰳽 ranges")
	end
	if features and features.has_format then
		table.insert(parts, "󰀬 format")
	end

	if ft == "cuda" or (cmake and cmake.cuda_enabled) or (features and features.has_cuda_keywords) then
		local cuda_parts = { " CUDA" }
		if cmake and cmake.cuda_architectures and cmake.cuda_architectures ~= "" then
			table.insert(cuda_parts, "sm:" .. cmake.cuda_architectures)
		end
		if cmake and cmake.cuda_rdc then
			table.insert(cuda_parts, "rdc:" .. cmake.cuda_rdc)
		end
		if cmake and cmake.cuda_runtime then
			table.insert(cuda_parts, "rt:" .. cmake.cuda_runtime)
		end
		table.insert(parts, table.concat(cuda_parts, " "))
	end

	return table.concat(parts, "  ")
end

local function is_haskell_buffer()
	local ft = vim.bo.filetype
	return ft == "haskell" or ft == "lhaskell" or ft == "cabal"
end

local haskell_context_cache = {
	cwd = nil,
	data = nil,
	timestamp = 0,
	ttl = 6000,
}

local function shell_first_line(cmd)
	local handle = io.popen(cmd)
	if not handle then
		return nil
	end
	local line = handle:read("*l")
	handle:close()
	if not line or line == "" then
		return nil
	end
	return vim.trim(line)
end

local function get_haskell_context_info()
	if not is_haskell_buffer() then
		return nil
	end

	local cwd = vim.fn.getcwd()
	local now = vim.loop.now()
	if haskell_context_cache.cwd ~= cwd then
		haskell_context_cache.cwd = cwd
		haskell_context_cache.data = nil
		haskell_context_cache.timestamp = 0
	end

	if haskell_context_cache.data and (now - haskell_context_cache.timestamp) < haskell_context_cache.ttl then
		return haskell_context_cache.data
	end

	local info = {
		tool = nil,
		ghc = nil,
		hls = false,
	}

	local cabal_file = vim.fs.find(function(name)
		return name:match("%.cabal$") ~= nil
	end, {
		path = cwd,
		upward = true,
		limit = 1,
		type = "file",
	})[1]

	if find_file("stack.yaml") then
		info.tool = "stack"
	elseif find_file("cabal.project") or cabal_file then
		info.tool = "cabal"
	end

	if info.tool == "stack" then
		info.ghc = shell_first_line("stack ghc -- --numeric-version 2>/dev/null")
	end

	if not info.ghc then
		info.ghc = shell_first_line("ghc --numeric-version 2>/dev/null")
	end

	for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
		if client.name == "hls" then
			info.hls = true
			break
		end
	end

	haskell_context_cache.data = info
	haskell_context_cache.timestamp = now
	return info
end

local function haskell_context_component()
	if not is_haskell_buffer() then
		return ""
	end

	local info = get_haskell_context_info() or {}
	local parts = { " Haskell" }

	if info.tool == "stack" then
		table.insert(parts, " Stack")
	elseif info.tool == "cabal" then
		table.insert(parts, " Cabal")
	end

	if info.ghc and info.ghc ~= "" then
		table.insert(parts, "󰘦 GHC " .. info.ghc)
	end

	if info.hls then
		table.insert(parts, " HLS")
	end

	return table.concat(parts, "  ")
end

local function is_python_buffer()
	return vim.bo.filetype == "python"
end

local python_context_cache = {
	cwd = nil,
	data = nil,
	timestamp = 0,
	ttl = 4000,
}

local function get_python_context_info()
	if not is_python_buffer() then
		return nil
	end

	local cwd = vim.fn.getcwd()
	local now = vim.loop.now()
	if python_context_cache.cwd ~= cwd then
		python_context_cache.cwd = cwd
		python_context_cache.data = nil
		python_context_cache.timestamp = 0
	end

	if python_context_cache.data and (now - python_context_cache.timestamp) < python_context_cache.ttl then
		return python_context_cache.data
	end

	local info = {
		venv = nil,
		python = nil,
		pyright = false,
	}

	local venv = vim.env.VIRTUAL_ENV
	if (not venv or venv == "") and vim.uv.fs_stat(cwd .. "/.venv/bin/python") then
		venv = cwd .. "/.venv"
	end
	if venv and venv ~= "" then
		info.venv = vim.fn.fnamemodify(venv, ":t")
	end

	local py = shell_first_line("python3 --version 2>/dev/null") or shell_first_line("python --version 2>/dev/null")
	if py then
		info.python = py:match("Python%s+([%d%.]+)")
	end

	for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
		if client.name == "pyright" then
			info.pyright = true
			break
		end
	end

	python_context_cache.data = info
	python_context_cache.timestamp = now
	return info
end

local function python_context_component()
	if not is_python_buffer() then
		return ""
	end

	local info = get_python_context_info() or {}
	local parts = { " Python" }

	if info.venv and info.venv ~= "" then
		table.insert(parts, "󰌠 " .. info.venv)
	end

	if info.python and info.python ~= "" then
		table.insert(parts, "󰔠 " .. info.python)
	end

	if info.pyright then
		table.insert(parts, " Pyright")
	end

	return table.concat(parts, "  ")
end

-- =============================================================================
-- 组件函数
-- =============================================================================

local function project_info_component()
	local info = get_project_info()
	if not info or not info.name then
		return ""
	end

	local str = "󱘹 " .. info.name

	if info.version then
		str = str .. "  󰑓 " .. info.version
	end

	if info.source then
		local source_icon = ""
		if info.source:match("CMake") then
			source_icon = " 󰔷 "
		elseif info.source:match("git") then
			source_icon = "  "
		end
		if source_icon ~= "" then
			str = str .. source_icon
		end
	end

	return str
end

local function winbar_filename()
	local filename = vim.fn.expand("%:t")
	if filename == "" then
		return "[No Name]"
	end

	local relative_path = vim.fn.expand("%:~:.")
	if relative_path == "" then
		relative_path = filename
	end

	local status = ""
	if vim.bo.readonly then
		status = " 󰌾 "
	elseif vim.bo.modified then
		status = "  "
	end

	return "󰈙 " .. relative_path .. status
end

local function winbar_build_info()
	local info = get_cmake_build_info()
	if not info then
		return ""
	end

	local components = {}

	if info.cmake_version then
		table.insert(components, "󰔷 " .. info.cmake_version)
	end

	if info.cxx_compiler then
		local icon = info.cxx_compiler == "GCC" and " " or (info.cxx_compiler == "Clang" and " " or " ")
		local ver = info.cxx_compiler_version and (" " .. info.cxx_compiler_version) or ""
		table.insert(components, icon .. info.cxx_compiler .. ver)
	end

	if info.cxx_standard then
		table.insert(components, " C++" .. info.cxx_standard)
	end

	if info.build_type then
		local icon = info.build_type:upper() == "DEBUG" and " "
			or info.build_type:upper() == "RELEASE" and " "
			or info.build_type:upper() == "RELWITHDEBINFO" and " "
			or " "
		table.insert(components, icon .. info.build_type)
	end

	if info.build_tool then
		local icon = info.build_tool == "Ninja" and "󰇥 " or (info.build_tool == "Make" and " " or " ")
		table.insert(components, icon .. info.build_tool)
	end

	if info.system_name then
		local sys_icon = info.system_name == "Linux" and "󰌽 "
			or info.system_name == "Windows" and " "
			or info.system_name == "Darwin" and "󰀵 "
			or "󰍹 "
		local sys_info = sys_icon .. info.system_name
		if info.system_processor then
			sys_info = sys_info .. "/" .. info.system_processor
		end
		table.insert(components, sys_info)
	end

	if info.cuda_enabled then
		local cuda_info = " CUDA"
		if info.nvcc_version then
			cuda_info = cuda_info .. " " .. info.nvcc_version
		end
		table.insert(components, cuda_info)
	end

	return #components > 0 and table.concat(components, "  ") or ""
end

local function git_info_component()
	local info = get_git_info()
	if not info then
		return ""
	end

	local components = {}

	if info.branch then
		local branch_icon = " "
		if info.behind > 0 then
			branch_icon = "  "
		end
		table.insert(components, branch_icon .. info.branch)
	end

	if info.commit_short then
		table.insert(components, "󰊢 " .. info.commit_short)
	end

	if info.ahead > 0 or info.behind > 0 then
		local status = ""
		if info.ahead > 0 then
			status = status .. " " .. info.ahead
		end
		if info.behind > 0 then
			status = status .. (status ~= "" and " " or "") .. " " .. info.behind
		end
		table.insert(components, status)
	end

	if info.changes > 0 then
		local changes_str = " " .. info.changes
		if info.staged > 0 then
			changes_str = changes_str .. " (󰄬 " .. info.staged .. ")"
		end
		table.insert(components, changes_str)
	end

	return #components > 0 and table.concat(components, "  ") or ""
end

local function code_stats_component()
	local stats = get_code_structure()
	if not stats then
		return ""
	end

	local parts = {}
	if stats.todo_count > 0 then
		table.insert(parts, "󰗡 " .. stats.todo_count)
	end
	if stats.fixme_count > 0 then
		table.insert(parts, " " .. stats.fixme_count)
	end

	return #parts > 0 and table.concat(parts, " ") or ""
end

-- 新增：代码结构组件
local function code_structure_component()
	local stats = get_code_structure()
	if not stats then
		return ""
	end

	local parts = {}

	if stats.includes > 0 then
		table.insert(parts, "󰃗 " .. stats.includes)
	end

	if stats.functions > 0 then
		table.insert(parts, "󰊕 " .. stats.functions)
	end

	if stats.classes > 0 then
		table.insert(parts, "󰌗 " .. stats.classes)
	end

	return #parts > 0 and table.concat(parts, " ") or ""
end

-- 新增：编译数据库组件
local function compile_commands_component()
	local info = get_compile_commands_info()
	if not info then
		return ""
	end

	return "󰒋 compile_commands.json"
end

-- 新增：系统监控组件
local function system_monitor_component()
	local sys = get_system_info()
	local parts = {}

	if sys.cpu_usage then
		table.insert(parts, "󰍛 " .. math.floor(sys.cpu_usage) .. "%")
	end

	if sys.memory_percent then
		local color = sys.memory_percent > 80 and "  " or " "
		table.insert(parts, "󰍹 " .. sys.memory_percent .. "%")
	end

	return #parts > 0 and table.concat(parts, " ") or ""
end

-- 新增：编辑时长组件
local function edit_time_component()
	local time = get_edit_time()
	if not time then
		return ""
	end
	return "󰔟 " .. time
end

-- 新增：LSP 健康组件
local function lsp_health_component()
	local health = get_lsp_health()
	if not health then
		return "󰒙 No LSP"
	end

	if health.healthy == health.total then
		return "󰒙 " .. table.concat(health.names, ", ")
	else
		return "󰒙 ⚠ " .. table.concat(health.names, ", ")
	end
end

-- 新增：模式指示器组件
local function mode_indicator_component()
	local indicators = get_mode_indicators()
	return indicators or ""
end

-- 新增：远程开发组件
local function remote_info_component()
	local remote = get_remote_info()
	if not remote then
		return ""
	end

	local icon = remote.type == "SSH" and "󰣀" or ""
	return icon .. " " .. remote.host
end

-- 新增：时间组件
local function time_component()
	return "󰥔 " .. os.date("%H:%M")
end

-- 其他组件
local function file_size_component()
	local file = vim.fn.expand("%:p")
	if file == "" or not vim.loop.fs_stat(file) then
		return ""
	end

	local size = vim.loop.fs_stat(file).size
	if size < 1024 then
		return "󰅒 " .. size .. "B"
	elseif size < 1024 * 1024 then
		return "󰅒 " .. string.format("%.1f", size / 1024) .. "KB"
	else
		return "󰅒 " .. string.format("%.1f", size / 1024 / 1024) .. "MB"
	end
end

local function indent_component()
	local shiftwidth = vim.bo.shiftwidth
	local expandtab = vim.bo.expandtab

	if expandtab then
		return "󰌑 " .. shiftwidth
	else
		return "󰌑 TAB"
	end
end

local function file_modified_time_component()
	local file = vim.fn.expand("%:p")
	if file == "" then
		return ""
	end

	local stat = vim.loop.fs_stat(file)
	if not stat then
		return ""
	end

	local mtime = stat.mtime.sec
	local now = os.time()
	local diff = now - mtime

	if diff < 60 then
		return "󰅐 Now"
	elseif diff < 3600 then
		return "󰅐 " .. math.floor(diff / 60) .. "m"
	elseif diff < 86400 then
		return "󰅐 " .. math.floor(diff / 3600) .. "h"
	else
		return "󰅐 " .. os.date("%m/%d", mtime)
	end
end

local function line_count_component()
	local total = vim.fn.line("$")
	if total > 0 then
		return "󰈚 " .. total
	end
	return ""
end

local function venv_component()
	local venv = os.getenv("VIRTUAL_ENV")
	if venv then
		local name = venv:match("/([^/]+)$")
		if name then
			return " " .. name
		end
	end

	local conda_env = os.getenv("CONDA_DEFAULT_ENV")
	if conda_env then
		return " " .. conda_env
	end

	return ""
end

local function debug_component()
	local ok, dap = pcall(require, "dap")
	if ok and dap.session() then
		return " Debug"
	end
	return ""
end

local function macro_recording_component()
	local reg = vim.fn.reg_recording()
	if reg ~= "" then
		return "󰻗 @" .. reg
	end
	return ""
end

local function search_count_component()
	local ok, result = pcall(vim.fn.searchcount)
	if ok and result and result.total then
		return " " .. result.current .. "/" .. result.total
	end
	return ""
end

local function diagnostics_detailed()
	local diagnostics = vim.diagnostic.get(0)
	local errors = 0
	local warnings = 0
	local infos = 0
	local hints = 0

	for _, d in ipairs(diagnostics) do
		if d.severity == vim.diagnostic.severity.ERROR then
			errors = errors + 1
		elseif d.severity == vim.diagnostic.severity.WARN then
			warnings = warnings + 1
		elseif d.severity == vim.diagnostic.severity.INFO then
			infos = infos + 1
		elseif d.severity == vim.diagnostic.severity.HINT then
			hints = hints + 1
		end
	end

	local parts = {}
	if errors > 0 then table.insert(parts, " " .. errors) end
	if warnings > 0 then table.insert(parts, " " .. warnings) end
	if infos > 0 then table.insert(parts, " " .. infos) end
	if hints > 0 then table.insert(parts, " " .. hints) end

	return #parts > 0 and table.concat(parts, " ") or ""
end

local function license_component()
	local info = get_project_info()
	if info and info.license then
		return "󰿃 " .. info.license
	end
	return ""
end

-- =============================================================================
-- Autocmd 用于编辑时长追踪
-- =============================================================================
vim.api.nvim_create_autocmd("BufEnter", {
	callback = start_edit_timer,
	group = vim.api.nvim_create_augroup("EditTimer", { clear = true }),
})

-- =============================================================================
-- 调试命令
-- =============================================================================
vim.api.nvim_create_user_command("ProjectInfo", function()
	local info = get_project_info()
	if info then
		local msg = "📦 项目信息:\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━\n"
			.. "󱘹 名称：" .. (info.name or "nil") .. "\n"
			.. "󰑓 版本：" .. (info.version or "nil") .. "\n"
			.. "📝 描述：" .. (info.description or "nil") .. "\n"
			.. "📚 来源：" .. (info.source or "nil") .. "\n"
			.. "󰿃 许可证：" .. (info.license or "nil") .. "\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━"
		vim.notify(msg, vim.log.levels.INFO)
	else
		vim.notify("❌ 未找到项目信息", vim.log.levels.WARN)
	end
end, { desc = "显示项目信息" })

vim.api.nvim_create_user_command("GitInfo", function()
	local info = get_git_info()
	if info then
		local msg = " Git 信息:\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━\n"
			.. " 分支：" .. (info.branch or "nil") .. "\n"
			.. "󰊢 提交：" .. (info.commit_short or "nil") .. "\n"
			.. " 远程：" .. (info.remote or "nil") .. "\n"
			.. " Ahead: " .. (info.ahead or 0) .. "\n"
			.. " Behind: " .. (info.behind or 0) .. "\n"
			.. " 变更：" .. (info.changes or 0) .. "\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━"
		vim.notify(msg, vim.log.levels.INFO)
	else
		vim.notify("❌ 不在 Git 仓库中", vim.log.levels.WARN)
	end
end, { desc = "显示 Git 信息" })

vim.api.nvim_create_user_command("CodeStats", function()
	local stats = get_code_structure()
	if stats then
		local msg = "📊 代码结构:\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━\n"
			.. "󰈚 行数：" .. stats.lines .. "\n"
			.. "󰃗 头文件：" .. stats.includes .. "\n"
			.. "󰊕 函数：" .. stats.functions .. "\n"
			.. "󰌗 类/结构：" .. stats.classes .. "\n"
			.. "󰗡 TODO: " .. stats.todo_count .. "\n"
			.. " FIXME: " .. stats.fixme_count .. "\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━"
		vim.notify(msg, vim.log.levels.INFO)
	else
		vim.notify("❌ 无法获取代码统计", vim.log.levels.WARN)
	end
end, { desc = "显示代码统计" })

vim.api.nvim_create_user_command("CMakeDebug", function()
	local info = get_cmake_build_info()
	if info then
		local msg = "✅ CMake 信息:\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━\n"
			.. "󱘹 项目：" .. (info.project_name or "nil") .. "\n"
			.. "󰑓 版本：" .. (info.project_version or "nil") .. "\n"
			.. " C++：" .. (info.cxx_compiler or "nil") .. " " .. (info.cxx_compiler_version or "") .. "\n"
			.. "󰘳 标准：C++" .. (info.cxx_standard or "nil") .. "\n"
			.. " 构建：" .. (info.build_type or "nil") .. "\n"
			.. "󰇥 工具：" .. (info.build_tool or "nil") .. "\n"
			.. "󰔷 CMake：" .. (info.cmake_version or "nil") .. "\n"
			.. "━━━━━━━━━━━━━━━━━━━━━━━━"
		vim.notify(msg, vim.log.levels.INFO)
	else
		vim.notify("❌ 未找到 CMakeCache.txt", vim.log.levels.WARN)
	end
end, { desc = "调试 CMake 信息" })

vim.api.nvim_create_user_command("SystemInfo", function()
	local sys = get_system_info()
	local msg = "󰍹 系统信息:\n"
		.. "━━━━━━━━━━━━━━━━━━━━━━━━\n"
		.. "󰍛 CPU: " .. (sys.cpu_usage and (math.floor(sys.cpu_usage) .. "%") or "N/A") .. "\n"
		.. "󰍹 内存：" .. (sys.memory_usage or "N/A") .. " (" .. (sys.memory_percent or "N/A") .. "%)\n"
		.. "━━━━━━━━━━━━━━━━━━━━━━━━"
	vim.notify(msg, vim.log.levels.INFO)
end, { desc = "显示系统信息" })

vim.api.nvim_create_user_command("ClearAllCache", function()
	project_cache.data = nil
	project_cache.timestamp = 0
	cmake_cache.data = nil
	cmake_cache.timestamp = 0
	git_cache.data = nil
	git_cache.timestamp = 0
	vim.notify("🗑️ 所有缓存已清除", vim.log.levels.INFO)
end, { desc = "清除所有缓存" })

-- =============================================================================
-- 插件配置
-- =============================================================================
return {
	{
		"SmiteshP/nvim-navic",
		dependencies = { "neovim/nvim-lspconfig" },
		opts = {
			lsp = { auto_attach = true },
			separator = "  ",
			highlight = true,
			depth_limit = 5,
			icons = {
				File = "󰈙 ",
				Module = "󰆧 ",
				Namespace = "󰦮 ",
				Package = "󰏗 ",
				Class = "󰌗 ",
				Method = "󰆧 ",
				Property = "󰜢 ",
				Field = "󰜢 ",
				Constructor = "󰆧 ",
				Enum = "󰒻 ",
				Interface = "󰜢 ",
				Function = "󰊕 ",
				Variable = "󰀫 ",
				Constant = "󰏿 ",
				String = "󰀬 ",
				Number = "󰎠 ",
				Boolean = "󰨙 ",
				Array = "󰅪 ",
				Object = "󰅪 ",
				Key = "󰌋 ",
				Null = "󰟢 ",
				EnumMember = "󰒻 ",
				Struct = "󰌗 ",
				Event = "󱐋 ",
				Operator = "󰆕 ",
				TypeParameter = "󰊄 ",
			},
		},
	},

	{
		"nvim-lualine/lualine.nvim",
		dependencies = {
			"SmiteshP/nvim-navic",
			"nvim-tree/nvim-web-devicons",
		},
		opts = function()
			local colors = {
				fg = "#ffffff",
				bg = "#1e222a",
				bg_soft = "#252a33",
				bg_dim = "#171b22",
				green = "#98c379",
				blue = "#61afef",
				cyan = "#56b6c2",
				yellow = "#e5c07b",
				orange = "#d19a66",
				purple = "#c678dd",
				red = "#e06c75",
				gray = "#828997",
				white = "#ffffff",
				bright_green = "#00ff00",
			}

			return {
				options = {
					theme = "auto",
					component_separators = { left = "│", right = "│" },
					section_separators = { left = "", right = "" },
					disabled_filetypes = { statusline = { "dashboard", "alpha", "lazy" }, winbar = { "dashboard", "alpha", "lazy" } },
					globalstatus = true,
					always_divide_middle = true,
					icons_enabled = true,
				},

				sections = {
					lualine_a = {
						{
							"mode",
							icon = "󰘳 ",
							padding = { left = 1, right = 1 },
							separator = { right = "" },
							color = { fg = colors.bg_dim, bg = colors.green, gui = "bold" },
						},
					},
					lualine_b = {
						{
							"branch",
							icon = " ",
							color = { fg = colors.yellow, gui = "bold" },
						},
						{
							git_info_component,
							cond = function()
								return get_git_info() ~= nil
							end,
							color = { fg = colors.yellow },
						},
						{
							"diff",
							symbols = { added = " ", modified = " ", removed = " " },
							color = { fg = colors.green },
						},
					},
					lualine_c = {
						{
							venv_component,
							cond = function()
								return os.getenv("VIRTUAL_ENV") or os.getenv("CONDA_DEFAULT_ENV")
							end,
							color = { fg = colors.green, gui = "bold" },
						},
						{
							debug_component,
							color = { fg = colors.red, gui = "bold" },
						},
						{
							macro_recording_component,
							color = { fg = colors.orange, gui = "bold" },
						},
						{
							license_component,
							color = { fg = colors.purple },
						},
					},
					lualine_x = {
						{
							search_count_component,
							color = { fg = colors.purple },
						},
						{
							code_stats_component,
							color = { fg = colors.orange },
						},
						{
							function()
								local clients = vim.lsp.get_clients({ bufnr = 0 })
								if #clients == 0 then
									return ""
								end
								local names = {}
								for _, c in ipairs(clients) do
									table.insert(names, c.name)
								end
								return "  " .. table.concat(names, ", ")
							end,
							color = { fg = colors.blue, gui = "bold" },
						},
						{
							diagnostics_detailed,
							color = { fg = colors.red },
						},
					},
					lualine_y = {
						{
							"encoding",
							icon = "󰿅 ",
							cond = function()
								local enc = vim.o.fileencoding
								return enc and enc ~= "" and enc ~= "utf-8"
							end,
							color = { fg = colors.cyan },
						},
						{
							"fileformat",
							icon = "󰄑 ",
							symbols = { unix = "LF", dos = "CRLF", mac = "CR" },
							color = { fg = colors.cyan },
						},
						{
							indent_component,
							color = { fg = colors.cyan },
						},
						{
							file_size_component,
							color = { fg = colors.purple },
						},
						{
							file_modified_time_component,
							color = { fg = colors.gray },
						},
						{
							line_count_component,
							color = { fg = colors.orange },
						},
					},
					lualine_z = {
						{
							"progress",
							icon = "󰗠 ",
							display = function()
								local current = vim.fn.line(".")
								local total = vim.fn.line("$")
								local percent = total > 0 and math.floor(current / total * 100) or 0
								return current .. "/" .. total .. " (" .. percent .. "%)"
							end,
							color = { fg = "#1e222a", bg = colors.blue, gui = "bold" },
						},
						{
							"location",
							padding = { left = 1, right = 1 },
							color = { fg = "#1e222a", bg = colors.blue, gui = "bold" },
						},
					},
				},

				winbar = {
					lualine_a = {
						{
							project_info_component,
							cond = function()
								return get_project_info() ~= nil
							end,
							separator = { right = "" },
							color = { fg = colors.white, bg = colors.bg_soft, gui = "bold,italic" },
						},
					},
					lualine_b = {},
					lualine_c = {
						{
							winbar_filename,
							color = { fg = colors.white, bg = colors.bg_dim, gui = "bold" },
						},
						{
							function()
								return require("nvim-navic").get_location()
							end,
							cond = function()
								return require("nvim-navic").is_available()
							end,
							color = { fg = "#b0b0b0", bg = colors.bg_dim },
						},
					},
					lualine_x = {
						{
							cxx_context_component,
							cond = function()
								return is_c_family_buffer()
							end,
							color = { fg = colors.cyan, bg = colors.bg_dim, gui = "bold" },
						},
						{
							haskell_context_component,
							cond = function()
								return is_haskell_buffer()
							end,
							color = { fg = colors.purple, bg = colors.bg_dim, gui = "bold" },
						},
						{
							python_context_component,
							cond = function()
								return is_python_buffer()
							end,
							color = { fg = colors.blue, bg = colors.bg_dim, gui = "bold" },
						},
						{
							winbar_build_info,
							cond = function()
								return find_cmake_cache() ~= nil
							end,
							separator = { left = "" },
							color = { fg = colors.bright_green, bg = colors.bg_soft, gui = "bold" },
						},
					},
					lualine_y = {},
					lualine_z = {},
				},

				inactive_winbar = {
					lualine_a = {},
					lualine_b = {},
					lualine_c = { { "filename", path = 1 } },
					lualine_x = {},
					lualine_y = {},
					lualine_z = {},
				},

				inactive_sections = {
					lualine_a = {},
					lualine_b = {},
					lualine_c = { "filename" },
					lualine_x = { "location" },
					lualine_y = {},
					lualine_z = {},
				},
				tabline = {},
				extensions = { "lazy", "quickfix", "fzf", "toggleterm" },
			}
		end,
	},
}
