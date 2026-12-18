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

if [ "$packages" -eq 1 ]; then
  command -v pacman >/dev/null || { echo 'Arch Linux/pacman required.' >&2; exit 1; }
  sudo pacman -S --needed hyprland hyprlock hypridle quickshell rofi cava \
    alacritty thunar swayimg xdg-utils fcitx5 fcitx5-gtk fcitx5-qt fcitx5-chinese-addons \
    fcitx5-configtool xdg-desktop-portal xdg-desktop-portal-hyprland \
    xdg-desktop-portal-gtk polkit-gnome networkmanager network-manager-applet \
    blueman grim slurp wl-clipboard swaybg pavucontrol playerctl brightnessctl \
    xembedsniproxy tmux zsh
fi

backup_target() {
  target=$1
  if [ -e "$target" ] || [ -L "$target" ]; then
    destination="$backup$target"
    mkdir -p "$(dirname "$destination")"
    mv "$target" "$destination"
    printf 'Backed up %s to %s\n' "$target" "$destination"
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

copy_file() {
  source=$1
  target=$2
  [ -f "$source" ] || { echo "Missing source: $source" >&2; return 1; }
  mkdir -p "$(dirname "$target")"
  if [ -e "$target" ] || [ -L "$target" ]; then
    if [ -f "$target" ] && cmp -s "$source" "$target"; then return; fi
    backup_target "$target"
  fi
  cp -f "$source" "$target"
}

# ===== Hyprland: lua config + panel family + fan control =====
mkdir -p "$HOME/.config/hypr"
for name in "$repo"/hypr/hyprland.lua "$repo"/hypr/*.py "$repo"/hypr/hypr-fanctl "$repo"/hypr/hypr-fanctl.rules; do
  [ -f "$name" ] || continue
  copy_file "$name" "$HOME/.config/hypr/$(basename "$name")"
done
chmod +x "$HOME/.config/hypr/"*.py "$HOME/.config/hypr/hypr-fanctl" 2>/dev/null || true

# ===== Default image viewer =====
if [ -r /usr/share/applications/swayimg.desktop ]; then
  bash "$repo/hypr/set-image-defaults.sh"
fi

# ===== QuickShell bar =====
link_path "$repo/quickshell" "$HOME/.config/quickshell"

# ===== Rofi / cava =====
mkdir -p "$HOME/.config/rofi" "$HOME/.config/cava"
copy_file "$repo/rofi/config.rasi" "$HOME/.config/rofi/config.rasi"
# cava config is generated at runtime by the quickshell bar; nothing to deploy

# ===== GTK / Qt =====
mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"
copy_file "$repo/gtk/gtk-3.0/settings.ini" "$HOME/.config/gtk-3.0/settings.ini"
copy_file "$repo/gtk/gtk-4.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"
mkdir -p "$HOME/.config/qt6ct"
copy_file "$repo/qt6ct/qt6ct.conf" "$HOME/.config/qt6ct/qt6ct.conf"

# ===== fcitx5 (config dir linked; theme lives under ~/.local/share) =====
link_path "$repo/fcitx5" "$HOME/.config/fcitx5"
if [ -d "$repo/fcitx5/share-themes" ]; then
  for theme_dir in "$repo"/fcitx5/share-themes/*/; do
    theme=$(basename "$theme_dir")
    mkdir -p "$HOME/.local/share/fcitx5/themes"
    copy_file "$repo/fcitx5/share-themes/$theme/theme.conf" \
      "$HOME/.local/share/fcitx5/themes/$theme/theme.conf"
  done
fi

# ===== tmux / zsh =====
copy_file "$repo/tmux/tmux.conf" "$HOME/.tmux.conf"
copy_file "$repo/zsh/zshrc" "$HOME/.zshrc"
copy_file "$repo/zsh/p10k.zsh" "$HOME/.p10k.zsh"
# command-status oh-my-zsh plugin (used by zshrc plugins=())
# NOTE: only when oh-my-zsh is already installed — creating ~/.oh-my-zsh
# here would make zsh/scripts/install.sh skip the oh-my-zsh setup
if [ -d "$HOME/.oh-my-zsh" ] && [ -d "$repo/zsh/plugins/command-status" ]; then
  omz_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
  mkdir -p "$omz_custom/plugins"
  if [ ! -d "$omz_custom/plugins/command-status" ]; then
    cp -r "$repo/zsh/plugins/command-status" "$omz_custom/plugins/command-status"
    printf 'Installed command-status plugin to %s\n' "$omz_custom/plugins/command-status"
  fi
fi

# ===== xdg-desktop-portal =====
link_path "$repo/xdg-desktop-portal" "$HOME/.config/xdg-desktop-portal"

# ===== systemd user units =====
mkdir -p "$HOME/.config/systemd/user"
copy_file "$repo/systemd/user/mihomo-core.service" "$HOME/.config/systemd/user/mihomo-core.service"
# dunst mask: notif-blackhole.py owns org.freedesktop.Notifications instead
if [ ! -e "$HOME/.config/systemd/user/dunst.service" ] && [ ! -L "$HOME/.config/systemd/user/dunst.service" ]; then
  ln -s /dev/null "$HOME/.config/systemd/user/dunst.service"
  printf 'Masked dunst.service (notification blackhole handles notifications)\n'
fi

# ===== bin scripts =====
link_path "$repo/bin/hyprland-keybinds" "$HOME/.local/bin/hyprland-keybinds"
chmod +x "$repo/bin/hyprland-keybinds" 2>/dev/null || true
mkdir -p "$HOME/.local/bin"
copy_file "$repo/bin/update-vless-subscription" "$HOME/.local/bin/update-vless-subscription"
chmod 700 "$HOME/.local/bin/update-vless-subscription"

# ===== alacritty (has its own module installer; just link config) =====
if [ -f "$repo/alacritty/alacritty.toml" ]; then
  link_path "$repo/alacritty" "$HOME/.config/alacritty"
fi

# ===== neovim (self-contained config; lazy.nvim installs plugins on first run) =====
link_path "$repo/nvim" "$HOME/.config/nvim"

if [ "$system" -eq 1 ]; then
  sudo systemctl enable NetworkManager
  # sddm display manager + hypr-glass theme
  command -v sddm >/dev/null 2>&1 && sudo systemctl enable sddm || true
  if [ -f "$repo/sddm/hypr-glass/install.sh" ]; then
    sudo sh "$repo/sddm/hypr-glass/install.sh"
  fi
fi

systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable mihomo-core.service 2>/dev/null || true

if command -v Hyprland >/dev/null 2>&1 && [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  Hyprland -c "$HOME/.config/hypr/hyprland.lua" --verify-config >/dev/null
  echo 'Hyprland configuration: ok'
else
  echo 'Hyprland configuration linked (verification deferred until a graphical session).'
fi
echo 'Installation complete.'
[ -d "$backup" ] && printf 'Backups: %s\n' "$backup"
