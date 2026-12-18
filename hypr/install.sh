#!/usr/bin/env bash
set -Eeuo pipefail

repo_dir=$(cd -- "$(dirname -- "$0")/.." && pwd)
install_packages=1
only_hypr=0
for arg in "$@"; do
  case "$arg" in
    --no-packages) install_packages=0 ;;
    --only-hypr) install_packages=0; only_hypr=1 ;;
    -h|--help) echo 'Usage: ./hypr/install.sh [--only-hypr|--no-packages]'; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

if (( install_packages )); then
  [[ -f /etc/arch-release ]] || { echo 'This script requires Arch Linux.' >&2; exit 1; }
  # quickshell: the status bar; cava: audio spectrum; rofi: launcher;
  # xembedsniproxy: tray icons via sni-proxy.py
  packages=(hyprland hyprlock hypridle quickshell rofi cava alacritty thunar swayimg xdg-utils \
    fcitx5 fcitx5-gtk fcitx5-qt fcitx5-chinese-addons fcitx5-configtool \
    xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
    polkit-gnome networkmanager network-manager-applet blueman grim slurp \
    wl-clipboard swaybg pavucontrol playerctl brightnessctl xembedsniproxy tmux)
  printf '%s\n\n' 'Installing Hyprland packages:'
  printf '  %s\n' "${packages[@]}"
  sudo pacman -S --needed "${packages[@]}"
fi

if (( only_hypr )); then
  target="$HOME/.config/hypr"
  backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
  if [ -L "$target" ]; then
    mkdir -p "$(dirname "$backup$target")"
    mv "$target" "$backup$target"
    printf 'Backed up %s to %s\n' "$target" "$backup$target"
  fi
  mkdir -p "$HOME/.config"
  mkdir -p "$target"
  # deploy lua config + the whole panel family (GTK4 popups, notification
  # blackhole, sni proxy, fan control)
  for name in "$repo_dir"/hypr/hyprland.lua "$repo_dir"/hypr/*.py \
              "$repo_dir"/hypr/hypr-fanctl "$repo_dir"/hypr/hypr-fanctl.rules; do
    [ -f "$name" ] || continue
    dest="$target/$(basename "$name")"
    if [ -e "$dest" ] || [ -L "$dest" ]; then
      mkdir -p "$(dirname "$backup$dest")"
      mv "$dest" "$backup$dest"
      printf 'Backed up non-config file %s to %s\n' "$dest" "$backup$dest"
    fi
    cp -f "$name" "$dest"
  done
  chmod +x "$target/"*.py "$target/hypr-fanctl" 2>/dev/null || true
  echo 'Hyprland Lua configuration + panels copied.'
  exit 0
fi

"$repo_dir/install.sh"
sudo systemctl enable NetworkManager 2>/dev/null || true
systemctl --user daemon-reload 2>/dev/null || true
if command -v Hyprland >/dev/null 2>&1 && [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  Hyprland -c "$HOME/.config/hypr/hyprland.lua" --verify-config >/dev/null
  echo 'Hyprland configuration: ok'
else
  echo 'Hyprland Lua configuration copied (verification deferred until a graphical session).'
fi
echo 'Installation complete.'
