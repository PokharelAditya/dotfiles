#!/usr/bin/env bash

INPUT="/usr/share/sddm/themes/silent/configs/skwd.conf"
OUTPUT="/usr/share/sddm/themes/silent/configs/skwd-wallpaper.conf"
DIR="/usr/share/sddm/themes/silent/backgrounds/"

json=$(skwd-helm current --json) || exit 1

match=$(echo "$json" | jq -r '
  .outputs[]
  | select(
      .connected == true
      and (.name == "eDP-1" or .name == "eDP-2")
      and (.type == "static" or .type == "video")
    )
  | .current
' | head -n 1)

if [[ -z "$match" ]]; then
  exit 0
fi

ext="${match##*.}"
dest="${DIR}skwd.${ext}"
cp "$match" "$dest"

sed 's|^background = ""|background = "skwd.'"${ext}"'"|g' "$INPUT" > "$OUTPUT"
