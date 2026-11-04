# Mihomo Core

该目录提供无图形界面的 Mihomo Core 配置流程。MetaCubeXD 的静态页面已预先放在 `mihomo/metacubexd`，安装时直接复制到用户配置目录。订阅地址不会写入仓库，而是首次运行时保存到 `~/.config/mihomo/subscription-url`，权限为 `600`。

## 安装

```bash
./mihomo/install.sh
```

## 更新 VLESS 订阅

```bash
update-vless-subscription 'https://你的订阅地址'
```

以后无需再次输入：

```bash
update-vless-subscription
```

脚本会把 Base64 编码的 `vless://` 节点转换为 Mihomo YAML，写入 `~/.config/mihomo/config.yaml`，并重启用户服务。

## WebUI

配置启用了本机 API（不设置 API 密钥）：

```text
http://127.0.0.1:9090
```

MetaCubeXD 页面已由安装脚本复制到 Mihomo 的 UI 目录，直接访问：

```bash
http://127.0.0.1:9090/ui
```

API 仅监听 `127.0.0.1`，不会暴露到局域网；由于不设置密钥，请不要把监听地址改为 `0.0.0.0`。
