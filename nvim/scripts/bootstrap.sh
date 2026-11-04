#!/usr/bin/env bash

set -Eeuo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(cd -- "$script_dir/.." && pwd)
install_system=1
install_mason=1

usage() {
	cat <<'EOF'
Usage: ./scripts/bootstrap.sh [options]

Initialize this Neovim configuration after cloning it.

Options:
  --skip-system  Do not install operating-system packages
  --skip-mason   Do not install Mason language tools
  -h, --help     Show this help
EOF
}

while (($#)); do
	case "$1" in
		--skip-system) install_system=0 ;;
		--skip-mason) install_mason=0 ;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			printf 'Unknown option: %s\n\n' "$1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

if ((install_system)); then
	"$script_dir/install-system-deps.sh"
fi

for command_name in nvim git; do
	if ! command -v "$command_name" >/dev/null 2>&1; then
		printf 'Required command not found: %s\n' "$command_name" >&2
		exit 1
	fi
done

if ! nvim --clean --headless "+lua local v=vim.version(); if v.major == 0 and v.minor < 11 then error('Neovim >= 0.11 is required, found '..tostring(v)) end" +qa; then
	printf 'Neovim 0.11 or newer is required.\n' >&2
	exit 1
fi

export NVIM_BOOTSTRAP_ROOT="$repo_dir"
nvim_base=(
	nvim
	--headless
	--cmd "lua vim.opt.runtimepath:prepend(vim.env.NVIM_BOOTSTRAP_ROOT)"
	-u "$repo_dir/init.lua"
)

printf '\n==> Synchronizing lazy.nvim plugins\n'
"${nvim_base[@]}" "+Lazy! sync" +qa

if ((install_mason)); then
	mason_packages=$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$script_dir/mason-packages.txt" | tr '\n' ' ')
	printf '\n==> Installing Mason tools\n'
	# Mason documents this headless form and waits for requested installs before qall.
	"${nvim_base[@]}" "+MasonInstall $mason_packages" +qall
fi

printf '\n==> Verifying configuration startup\n'
"${nvim_base[@]}" +qa

printf '\nNeovim bootstrap completed successfully.\n'
printf 'Config: %s\n' "$repo_dir"

