#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="${SCRIPT_DIR}/laptop.png"
OUTPUT="${SCRIPT_DIR}/laptop.gif"

# Usage:
#   ./animate-laptop.sh [LINE_COLOR]
# Examples:
#   ./animate-laptop.sh
#   ./animate-laptop.sh '#b7d085'
#   BASE_COLOR='#3b4754' LINE_COLOR='#00e5ff' FRAMES=40 DELAY=4 ./animate-laptop.sh
LINE_COLOR="${1:-${LINE_COLOR:-#00e5ff}}"
BASE_COLOR="${BASE_COLOR:-#465362}"
FRAMES="${FRAMES:-40}"
DELAY="${DELAY:-4}"
ALPHA_THRESHOLD="${ALPHA_THRESHOLD:-30%}"

if ! command -v magick >/dev/null 2>&1; then
    printf 'error: ImageMagick (magick) is required\n' >&2
    exit 1
fi

if [[ ! -f "$SOURCE" ]]; then
    printf 'error: source image not found: %s\n' "$SOURCE" >&2
    exit 1
fi

read -r WIDTH HEIGHT < <(magick identify -format '%w %h\n' "$SOURCE")

# Derive a bright white-tinted hot core from LINE_COLOR unless explicitly set
if [[ -z "${CORE_COLOR:-}" ]]; then
    core_hex="$(magick "xc:${LINE_COLOR}" -fill '#ffffff' -colorize 82 -depth 8 -format '%[hex:u.p{0,0}]' info:)"
    CORE_COLOR="#${core_hex}"
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Extract a crisp binary alpha mask so fine blueprint lines survive GIF's 1-bit transparency
magick "$SOURCE" -alpha extract -threshold "$ALPHA_THRESHOLD" "$TMP_DIR/alpha.png"

# Build a 1D color lookup table: BASE_COLOR -> LINE_COLOR -> bright CORE_COLOR
magick \
    \( -size '1x196' "gradient:${BASE_COLOR}-${LINE_COLOR}" -rotate -90 \) \
    \( -size '1x60' "gradient:${LINE_COLOR}-${CORE_COLOR}" -rotate -90 \) \
    +append "$TMP_DIR/clut.png"

# Build a 1px-wide asymmetric electrical pulse strip (long glowing tail on top,
# bright leading surge at the bottom traveling downward)
TAIL_H=$((HEIGHT * 24 / 100))
HEAD_H=$((HEIGHT * 3 / 100))
PULSE_H=$((TAIL_H + HEAD_H))

magick \
    \( -size "1x${TAIL_H}" 'gradient:black-white' -evaluate Pow 2.2 \) \
    \( -size "1x${HEAD_H}" 'gradient:white-black' -evaluate Pow 1.4 \) \
    -append "$TMP_DIR/clut.png" -clut "$TMP_DIR/pulse_strip.png"

# Generate frames with the electrical pulse sweeping smoothly from top to bottom
# strictly along the blueprint outlines, keeping the background transparent
for ((frame = 0; frame < FRAMES; frame++)); do
    pulse_y=$((-PULSE_H + (HEIGHT + PULSE_H) * frame / FRAMES))
    frame_file="$(printf '%s/frame-%04d.png' "$TMP_DIR" "$frame")"

    magick -size "1x${HEIGHT}" "xc:${BASE_COLOR}" \
        "$TMP_DIR/pulse_strip.png" -geometry "+0+${pulse_y}" -compose Over -composite \
        -scale "${WIDTH}x${HEIGHT}!" \
        "$TMP_DIR/alpha.png" -alpha Off -compose CopyOpacity -composite \
        "$frame_file"
done

# Assemble looping transparent GIF (every frame shares the exact same alpha mask,
# so -dispose None + OptimizeTransparency avoids flicker and keeps size small)
magick -dispose None -delay "$DELAY" "$TMP_DIR"/frame-*.png \
    -loop 0 -layers OptimizeTransparency "$OUTPUT"

printf 'created %s (%dx%d, %d frames, color %s)\n' "$OUTPUT" "$WIDTH" "$HEIGHT" "$FRAMES" "$LINE_COLOR"
