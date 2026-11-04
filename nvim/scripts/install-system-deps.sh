#!/usr/bin/env bash

set -Eeuo pipefail

as_root() {
	if ((EUID == 0)); then
		"$@"
	elif command -v sudo >/dev/null 2>&1; then
		sudo "$@"
	else
		printf 'Root privileges are required, but sudo is unavailable.\n' >&2
		exit 1
	fi
}

printf '==> Installing system dependencies\n'

if command -v pacman >/dev/null 2>&1; then
	as_root pacman -S --needed --noconfirm \
		neovim git ripgrep fzf base-devel curl unzip bat universal-ctags \
		nodejs npm python python-pip cmake ninja gdb lldb \
		xclip wl-clipboard trash-cli lazygit
elif command -v apt-get >/dev/null 2>&1; then
	as_root apt-get update
	as_root apt-get install -y \
		neovim git ripgrep fzf build-essential curl unzip bat universal-ctags \
		nodejs npm python3 python3-pip cmake ninja-build gdb lldb \
		xclip wl-clipboard trash-cli
elif command -v dnf >/dev/null 2>&1; then
	as_root dnf install -y \
		neovim git ripgrep fzf gcc gcc-c++ make curl unzip bat ctags \
		nodejs npm python3 python3-pip cmake ninja-build gdb lldb \
		xclip wl-clipboard trash-cli
elif command -v brew >/dev/null 2>&1; then
	brew install \
		neovim git ripgrep fzf make curl unzip bat universal-ctags \
		node python cmake ninja gdb llvm lazygit trash
else
	printf '%s\n' \
		'Unsupported package manager.' \
		'Install Neovim >= 0.11, Git, ripgrep, fzf, a C compiler, make, Node.js, Python, curl and unzip.' >&2
	exit 1
fi
