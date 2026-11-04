#!/usr/bin/env bash
set -Eeuo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
command -v pacman >/dev/null 2>&1 && sudo pacman -S --needed fcitx5 fcitx5-gtk fcitx5-qt fcitx5-chinese-addons fcitx5-configtool
target="$HOME/.config/fcitx5"
mkdir -p "$target"
cp -a "$repo/fcitx5/." "$target/"
chmod -R u+rwX "$target"
echo "Fcitx5 configuration copied to $target"
