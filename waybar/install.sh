#!/usr/bin/env bash
set -Eeuo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
command -v pacman >/dev/null 2>&1 && sudo pacman -S --needed waybar
target="$HOME/.config/waybar"
mkdir -p "$target"
cp -a "$repo/waybar/." "$target/"
chmod -R u+rwX "$target"
echo "Waybar configuration copied to $target"
