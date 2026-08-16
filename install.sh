#!/usr/bin/env bash
set -Eeuo pipefail
repo=$(cd "$(dirname "$0")" && pwd)
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
packages=0
system=0

for arg in "$@"; do
  case "$arg" in
    --packages) packages=1 ;;
    --system) system=1 ;;
    --all) packages=1; system=1 ;;
    -h|--help) echo 'Usage: ./install.sh [--packages] [--system] [--all]'; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

backup_target() {
  target=$1
  if [ -e "$target" ] || [ -L "$target" ]; then
    destination="$backup$target"
    mkdir -p "$(dirname "$destination")"
    mv "$target" "$destination"
    printf 'Backed up %s to %s\\n' "$target" "$destination"
  fi
}

link_path() {
  source=$1
  target=$2
  [ -e "$source" ] || { echo "Missing source: $source" >&2; exit 1; }
  mkdir -p "$(dirname "$target")"
  if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then return; fi
  backup_target "$target"
  ln -s "$source" "$target"
}

if [ "$packages" -eq 1 ]; then
  command -v pacman >/dev/null || { echo 'Arch Linux/pacman required.' >&2; exit 1; }
  sudo pacman -S --needed hyprland waybar rofi-wayland alacritty thunar \\
    fcitx5 fcitx5-gtk fcitx5-qt fcitx5-chinese-addons fcitx5-configtool \\
    xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \\
    polkit-gnome networkmanager network-manager-applet blueman grim slurp \\
    wl-clipboard swaybg pavucontrol playerctl hyprlock hypridle tmux
fi

link_path "$repo/hypr" "$HOME/.config/hypr"
link_path "$repo/waybar" "$HOME/.config/waybar"
link_path "$repo/fcitx5" "$HOME/.config/fcitx5"
link_path "$repo/xdg-desktop-portal" "$HOME/.config/xdg-desktop-portal"
link_path "$repo/systemd/user/mihomo-core.service" "$HOME/.config/systemd/user/mihomo-core.service"
link_path "$repo/bin/hyprland-keybinds" "$HOME/.local/bin/hyprland-keybinds"
chmod +x "$repo/bin/hyprland-keybinds"

if [ "$system" -eq 1 ]; then
  sudo systemctl enable NetworkManager
  command -v sddm >/dev/null 2>&1 && sudo systemctl enable sddm || true
fi

systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable mihomo-core.service 2>/dev/null || true
if command -v Hyprland >/dev/null 2>&1; then
  Hyprland -c "$HOME/.config/hypr/hyprland.conf" --verify-config >/dev/null
  echo 'Hyprland configuration: ok'
fi
echo 'Installation complete.'
[ -d "$backup" ] && printf 'Backups: %s\\n' "$backup"
