#!/bin/sh
# Install hypr-glass system-wide and make it SDDM's current theme.
# Needs root:   sudo sh ~/.config/sddm/hypr-glass/install.sh
set -eu

dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
name=hypr-glass

install -dm 755 "/usr/share/sddm/themes/$name"
install -m 644 "$dir/Main.qml" "$dir/theme.conf" "$dir/metadata.desktop" \
    "/usr/share/sddm/themes/$name/"

install -dm 755 /etc/sddm.conf.d
printf '[Theme]\nCurrent=%s\n' "$name" > "/etc/sddm.conf.d/10-theme.conf"

echo "Installed $name to /usr/share/sddm/themes/ and set [Theme] Current=$name"
echo "Takes effect at the next logout / reboot."
