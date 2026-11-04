#!/usr/bin/env bash
set -Eeuo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
command -v pacman >/dev/null 2>&1 && sudo pacman -S --needed xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
target="$HOME/.config/xdg-desktop-portal"
mkdir -p "$target"
cp -a "$repo/xdg-desktop-portal/." "$target/"
chmod -R u+rwX "$target"
echo "Portal configuration copied to $target"
