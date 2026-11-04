#!/usr/bin/env bash
set -Eeuo pipefail

repo_dir=$(cd -- "$(dirname -- "$0")/.." && pwd)
command -v pacman >/dev/null 2>&1 || { echo 'Arch Linux/pacman required.' >&2; exit 1; }
sudo pacman -S --needed mihomo curl python
mkdir -p "$HOME/.config/mihomo" "$HOME/.local/bin" "$HOME/.config/systemd/user"
rm -rf "$HOME/.config/mihomo/ui"
mkdir -p "$HOME/.config/mihomo/ui/metacubexd"
cp -a "$repo_dir/mihomo/metacubexd/." "$HOME/.config/mihomo/ui/metacubexd/"
cp -f "$repo_dir/systemd/user/mihomo-core.service" "$HOME/.config/systemd/user/mihomo-core.service"
cp -f "$repo_dir/bin/update-vless-subscription" "$HOME/.local/bin/update-vless-subscription"
chmod 700 "$HOME/.local/bin/update-vless-subscription"
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable mihomo-core.service 2>/dev/null || true
cat <<'EOF'
Mihomo Core 已安装。首次更新订阅：
  update-vless-subscription 'https://你的订阅地址'

后续更新可直接运行：
  update-vless-subscription

API 地址：
  http://127.0.0.1:9090

WebUI：
  http://127.0.0.1:9090/ui
EOF
