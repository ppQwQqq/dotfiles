local M = {}

local manual = {
	overview = {
		title = "Binary / Assembly Tool Manual",
		lines = {
			"Commands are shown for reference only. This plugin never executes them.",
			"Use safe output paths and keep the original binary unchanged.",
			"",
			"Recommended workflow:",
			"  1. Inspect first: file, readelf, objdump, hexdump.",
			"  2. Convert to a new output file only.",
			"  3. Verify output size/type/checksum before using it.",
			"",
			"Tools:",
			"  objdump   disassemble and inspect sections/symbols/relocations",
			"  readelf   inspect ELF headers, sections, symbols, notes, DWARF",
			"  objcopy   copy/convert/extract binary and ELF objects",
			"  xxd       hex dump and safe plain-hex to binary conversion",
			"  hexdump   byte-level inspection",
			"  nm        symbols",
			"  size      section sizes",
			"  strings   printable strings",
			"  addr2line address to source location",
			"  strip     remove symbols/debug info; use with care",
			"",
			"Blocked patterns are documented under :BinManual blocked.",
		},
	},
	objdump = {
		title = "objdump",
		lines = {
			"Common inspection:",
			"  $ objdump -f a.out",
			"  $ objdump -h a.out",
			"  $ objdump -p a.out",
			"  $ objdump -t a.out",
			"  $ objdump -T a.out",
			"  $ objdump -r a.out",
			"  $ objdump -R a.out",
			"",
			"Disassembly:",
			"  $ objdump -d a.out",
			"  $ objdump -d -Mintel a.out",
			"  $ objdump -D -Mintel a.out",
			"  $ objdump -d --source --line-numbers a.out",
			"  $ objdump -d -j .text a.out",
			"",
			"Raw binary disassembly:",
			"  $ objdump -D -b binary -m i386:x86-64 -Mintel blob.bin",
			"  $ objdump -D -b binary -m i386 -Mintel blob.bin",
			"  $ objdump -D -b binary -m aarch64 blob.bin",
			"",
			"Section bytes:",
			"  $ objdump -s a.out",
			"  $ objdump -s -j .rodata a.out",
			"",
			"Useful flags:",
			"  -C demangle C++ names",
			"  -w wide output",
			"  --visualize-jumps=color show jump flow when supported",
		},
	},
	readelf = {
		title = "readelf / ELF inspection",
		lines = {
			"ELF headers:",
			"  $ readelf -h a.out",
			"  $ readelf -lW a.out",
			"  $ readelf -SW a.out",
			"",
			"Symbols and relocations:",
			"  $ readelf -sW a.out",
			"  $ readelf --dyn-syms -W a.out",
			"  $ readelf -rW a.out",
			"",
			"Dynamic linking:",
			"  $ readelf -dW a.out",
			"  $ readelf --version-info a.out",
			"  $ ldd a.out",
			"",
			"Notes, unwind, debug:",
			"  $ readelf -n a.out",
			"  $ readelf -u a.out",
			"  $ readelf --debug-dump=info a.out",
			"  $ readelf --debug-dump=decodedline a.out",
			"",
			"Quick file type check:",
			"  $ file a.out",
		},
	},
	objcopy = {
		title = "objcopy",
		lines = {
			"Always write to a new output file.",
			"",
			"ELF to flat binary:",
			"  $ objcopy -O binary input.elf output.bin",
			"",
			"Extract one section:",
			"  $ objcopy --only-section=.text -O binary input.elf text.bin",
			"  $ objcopy --dump-section .rodata=rodata.bin input.elf",
			"",
			"Binary blob to relocatable object:",
			"  $ objcopy -I binary -O elf64-x86-64 -B i386:x86-64 blob.bin blob.o",
			"  $ objcopy -I binary -O elf32-i386 -B i386 blob.bin blob.o",
			"",
			"Intel HEX / S-record conversions:",
			"  $ objcopy -I ihex -O binary input.hex output.bin",
			"  $ objcopy -I srec -O binary input.srec output.bin",
			"  $ objcopy -I binary -O ihex input.bin output.hex",
			"  $ objcopy -I binary -O srec input.bin output.srec",
			"",
			"Add or rename sections:",
			"  $ objcopy --add-section .payload=payload.bin input.elf output.elf",
			"  $ objcopy --rename-section .data=.mydata input.elf output.elf",
			"",
			"Warning:",
			"  strip/remove-section operations are destructive for debugging.",
			"  Prefer output files like output.stripped.elf.",
		},
	},
	xxd = {
		title = "xxd / hex <-> binary",
		lines = {
			"Hex dump:",
			"  $ xxd -g 1 -c 16 file.bin",
			"  $ xxd -g 4 -c 16 file.bin",
			"  $ xxd -p file.bin",
			"",
			"Plain hex to binary:",
			"  $ xxd -r -p input.hex output.bin",
			"  $ printf '4142430a' | xxd -r -p > output.bin",
			"",
			"Patch-style dump and reverse:",
			"  $ xxd file.bin > file.hexpatch",
			"  $ xxd -r file.hexpatch output.bin",
			"",
			"Checks:",
			"  $ file output.bin",
			"  $ wc -c output.bin",
			"  $ sha256sum input.hex output.bin",
			"",
			"Do not reverse untrusted or edited hex into the original file path.",
		},
	},
	hexdump = {
		title = "hexdump / od",
		lines = {
			"Canonical view:",
			"  $ hexdump -C file.bin",
			"  $ hexdump -Cv file.bin",
			"",
			"Offset and grouping:",
			"  $ od -Ax -tx1z -v file.bin",
			"  $ od -Ax -tx4 -v file.bin",
			"  $ od -An -tx1 -v file.bin",
			"",
			"First bytes:",
			"  $ head -c 64 file.bin | hexdump -C",
			"  $ dd if=file.bin bs=1 skip=4096 count=128 status=none | hexdump -C",
		},
	},
	symbols = {
		title = "symbols / sizes / addresses",
		lines = {
			"Symbols:",
			"  $ nm -C a.out",
			"  $ nm -C --defined-only a.out",
			"  $ nm -D -C a.out",
			"",
			"Sizes:",
			"  $ size a.out",
			"  $ size -A a.out",
			"",
			"Address to source:",
			"  $ addr2line -e a.out 0x401000",
			"  $ addr2line -f -C -e a.out 0x401000",
			"",
			"Strings:",
			"  $ strings -a a.out",
			"  $ strings -a -n 8 a.out",
		},
	},
	strip = {
		title = "strip",
		lines = {
			"Prefer writing to a new output file:",
			"  $ strip --strip-debug input.elf -o output.nodebug.elf",
			"  $ strip --strip-all input.elf -o output.stripped.elf",
			"",
			"Preserve debug info separately:",
			"  $ objcopy --only-keep-debug input.elf input.debug",
			"  $ strip --strip-debug input.elf -o input.nodebug.elf",
			"  $ objcopy --add-gnu-debuglink=input.debug input.nodebug.elf",
			"",
			"Blocked in this manual:",
			"  $ strip --strip-all input.elf",
			"Reason: in-place stripping destroys symbols/debug info.",
		},
	},
	blocked = {
		title = "Blocked / dangerous patterns",
		lines = {
			"This plugin intentionally does not execute commands.",
			"These examples are shown as patterns to avoid.",
			"",
			"Do not overwrite input with output:",
			"  BLOCKED: objcopy -O binary input.elf input.elf",
			"  BLOCKED: xxd -r -p input.hex input.hex",
			"",
			"Do not write converted data to devices from an editor helper:",
			"  BLOCKED: dd if=image.bin of=/dev/sdX bs=4M",
			"  BLOCKED: xxd -r -p image.hex > /dev/mtd0",
			"  BLOCKED: objcopy -O binary firmware.elf /dev/sdX",
			"",
			"Do not destructively strip or edit production binaries in place:",
			"  BLOCKED: strip --strip-all app",
			"  BLOCKED: objcopy --remove-section=.debug_info app",
			"",
			"Do not execute unknown converted blobs:",
			"  BLOCKED: chmod +x blob && ./blob",
			"",
			"Safer alternatives:",
			"  write to a new output path",
			"  compare file type, size, checksum",
			"  inspect with readelf/objdump before using output",
		},
	},
}

local order = {
	"overview",
	"objdump",
	"readelf",
	"objcopy",
	"xxd",
	"hexdump",
	"symbols",
	"strip",
	"blocked",
}

local aliases = {
	elf = "readelf",
	hex = "xxd",
	hex2bin = "xxd",
	bin = "objcopy",
	bin2hex = "objcopy",
	nm = "symbols",
	size = "symbols",
	strings = "symbols",
	addr2line = "symbols",
	danger = "blocked",
}

local function tool_names()
	local names = vim.deepcopy(order)
	table.sort(names)
	return names
end

local function resolve_tool(name)
	if not name or name == "" then
		return "overview"
	end
	name = name:lower()
	return manual[name] and name or aliases[name]
end

local function append_section(lines, key)
	local section = manual[key]
	if not section then
		return
	end
	table.insert(lines, "# " .. section.title)
	table.insert(lines, "")
	vim.list_extend(lines, section.lines)
	table.insert(lines, "")
end

local function build_lines(tool)
	local lines = {
		"Binary Tools Manual",
		"Press q to close, y to copy command under cursor.",
		"",
	}

	if tool == "all" then
		for _, key in ipairs(order) do
			append_section(lines, key)
		end
	else
		append_section(lines, tool)
	end

	return lines
end

local function copy_command_under_cursor()
	local line = vim.api.nvim_get_current_line()
	local command = line:match("^%s*%$%s+(.+)$")
	if not command then
		vim.notify("No command on this line", vim.log.levels.WARN)
		return
	end

	vim.fn.setreg("+", command)
	vim.fn.setreg('"', command)
	vim.notify("Copied: " .. command, vim.log.levels.INFO)
end

function M.open(tool)
	tool = resolve_tool(tool)
	if not tool then
		vim.notify("Unknown binary tool manual topic", vim.log.levels.WARN)
		return
	end

	local lines = build_lines(tool)
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].filetype = "markdown"
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false

	local width = math.min(100, math.max(72, math.floor(vim.o.columns * 0.72)))
	local height = math.min(#lines + 2, math.max(18, math.floor(vim.o.lines * 0.76)))
	local row = math.max(1, math.floor((vim.o.lines - height) / 2))
	local col = math.max(0, math.floor((vim.o.columns - width) / 2))

	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = row,
		col = col,
		border = "rounded",
		title = " Binary Tools Manual ",
		title_pos = "center",
		style = "minimal",
	})

	vim.wo[win].wrap = false
	vim.wo[win].number = false
	vim.wo[win].relativenumber = false
	vim.wo[win].signcolumn = "no"

	require("core.keymaps").setup_bin_manual_mappings(buf, win, copy_command_under_cursor)
end

function M.pick()
	vim.ui.select(order, { prompt = "Binary tool manual" }, function(choice)
		if choice then
			M.open(choice)
		end
	end)
end

function M.setup()
	vim.api.nvim_create_user_command("BinManual", function(opts)
		M.open(opts.args ~= "" and opts.args or "overview")
	end, {
		nargs = "?",
		complete = function()
			return tool_names()
		end,
		desc = "Open binary and assembly tools manual",
	})

	vim.api.nvim_create_user_command("BinManualAll", function()
		M.open("all")
	end, {
		desc = "Open all binary and assembly tool manual topics",
	})

	vim.api.nvim_create_user_command("BinManualPick", function()
		M.pick()
	end, {
		desc = "Pick a binary and assembly tool manual topic",
	})
end

return M
