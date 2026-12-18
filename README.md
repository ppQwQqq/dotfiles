# dotfiles

Personal configuration files, organized by application.

```
dotfiles/
├── alacritty/          # Alacritty terminal emulator (linked to ~/.config)
│   ├── alacritty.toml
│   └── themes/
├── hypr/               # Hyprland — Lua config + GTK4 panel family
│   ├── hyprland.lua    # main config (Hyprland 0.56+ Lua parser)
│   ├── *panel.py       # vol/net/bt/cc/media/pkg/sys/tray/keybind panels
│   ├── notif-blackhole.py  # owns org.freedesktop.Notifications (dunst masked)
│   ├── sni-proxy.py    # tray icon bridge for xembedsniproxy
│   └── hypr-fanctl*    # GPU fan control (polkit rule + script)
├── quickshell/         # QuickShell status bar (hyprbar) — linked to ~/.config
├── rofi/               # rofi launcher config
├── nvim/               # Neovim config (lazy.nvim; plugins auto-install on first run)
├── tmux/               # tmux multiplexer
│   ├── tmux.conf       # incl. background-completion tab alerts (@done)
│   └── scripts/
├── zsh/                # Z shell — Oh My Zsh + powerlevel10k
│   ├── zshrc
│   ├── p10k.zsh
│   └── plugins/command-status/
├── fcitx5/             # fcitx5 config + tokyo-night theme (share-themes/)
├── sddm/               # hypr-glass login theme (installed system-wide by its install.sh)
├── gtk/  qt6ct/        # GTK/Qt appearance
├── mihomo/             # clash core service (subscription secrets NOT committed)
├── xdg-desktop-portal/ # portal config
├── systemd/user/       # mihomo-core.service (+ dunst mask applied by installer)
└── bin/                # helper scripts
```

## Quick Install

```bash
# Clone the repo
git clone https://github.com/ppqwqqq/dotfiles.git "$HOME/projs/dotfiles"
cd "$HOME/projs/dotfiles"

# Full desktop install (packages + all configs)
./install.sh --all

# Or module by module
./hypr/install.sh                    # hyprland + quickshell + panels
bash zsh/scripts/install.sh          # zsh + oh-my-zsh + p10k + plugins
bash tmux/scripts/install_plugins.sh # tmux plugin manager + plugins
```

## Modules

| Module | Description |
|---|---|
| [hypr](hypr/) | Hyprland Lua config + GTK4 panel family (vol/net/bt/media/pkg/sys/tray), notification blackhole, SNI proxy, fan control |
| [quickshell](quickshell/) | QuickShell bar — workspace/clock/net/cava spectrum, MPRIS module |
| [rofi](rofi/) | Application launcher (Super+D) |
| [nvim](nvim/) | Neovim with lazy.nvim, Clice for C/C++/CUDA, Tree-sitter, and TokyoNight |
| [alacritty](alacritty/) | GPU-accelerated terminal — Tokyo Night theme, FiraCode Nerd Font, 50K scrollback |
| [tmux](tmux/) | Terminal multiplexer — Neovim-aligned keybindings, Catppuccin status bar (top), background-completion tab alerts |
| [zsh](zsh/) | Shell — Oh My Zsh + powerlevel10k + vi mode + autosuggestions + command-status plugin |
| [fcitx5](fcitx5/) | Input method — tokyo-night themed candidate panel |
| [mihomo](mihomo/) | Proxy core user service |

## Notes

- On systems with a Linux backlight device, use the brightness keys or `Super+Ctrl+=` / `Super+Ctrl+-` to adjust screen brightness in 5% steps. Hold to repeat. The bindings use `brightnessctl` and leave keyboard LEDs alone.
- Thunar opens Swayimg for the image formats declared in `swayimg.desktop`. Hyprland centers the floating viewer on its monitor. The installer sets the image associations when Swayimg is installed, and `bash hypr/set-image-defaults.sh` reapplies them on their own.
- **waybar/** is legacy — the QuickShell bar replaced it (kept for reference)
- `bin/hyprland-keybinds` is legacy — keybindings live in `hypr/hyprland.lua` now
- secrets (mihomo `config.yaml`, `subscription-url`) are deployed by hand, never committed
- neovim 历史 fork：[2876225417/nvim](https://github.com/2876225417/nvim)（本仓库内 `nvim/` 为同步副本）
