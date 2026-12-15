#!/usr/bin/env bash
set -Eeuo pipefail

desktop=/usr/share/applications/swayimg.desktop
if [[ ! -r "$desktop" ]]; then
  echo 'Install swayimg before setting image defaults.' >&2
  exit 1
fi

IFS=';' read -r -a mime_types < <(sed -n 's/^MimeType=//p' "$desktop")
image_types=()
for mime in "${mime_types[@]}"; do
  [[ "$mime" == image/* ]] && image_types+=("$mime")
done

mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}"
xdg-mime default swayimg.desktop "${image_types[@]}"
