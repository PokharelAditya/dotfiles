#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="${SCRIPT_DIR}/laptop.png"
OUTPUT="${SCRIPT_DIR}/laptop.gif"

# Defaults (can be overridden via env vars or CLI args)
LINE_COLOR="${LINE_COLOR:-${color:-#00e5ff}}"
BASE_COLOR="${BASE_COLOR:-${base_color:-#465362}}"
CORE_COLOR="${CORE_COLOR:-${core_color:-}}"
FRAMES="${FRAMES:-${frames:-40}}"
DELAY="${DELAY:-${delay:-4}}"
TERM_WIDTH="${WIDTH:-${width:-}}"
CELL_PX="${CELL_PX:-${cell_px:-10}}"
ALPHA_THRESHOLD="${ALPHA_THRESHOLD:-}"

usage() {
    cat <<'EOF'
Usage: ./animate-laptop.sh [OPTIONS] [LINE_COLOR]

Options (CLI args or env vars):
  width=<cols>        Fastfetch logo width in terminal columns (e.g. width=40)
                      Scales GIF width to (width * cell_px) pixels (default: original size)
  cell_px=<px>        Pixels per terminal column when width is set (default: 10)
  color=<hex>         Electrical pulse color (default: #00e5ff)
  base_color=<hex>    Muted base blueprint color (default: #465362)
  core_color=<hex>    Bright leading surge color (default: auto-derived from color)
  frames=<n>          Total number of frames in the GIF loop (default: 40)
  delay=<cs>          Frame delay in centiseconds (1 unit = 10ms; default: 4 = 40ms)
  alpha=<pct>         Alpha threshold for GIF 1-bit transparency (default: 26% scaled, 30% full)

Examples:
  ./animate-laptop.sh width=40
  ./animate-laptop.sh width=40 color=#b7d085
  width=40 FRAMES=30 DELAY=5 ./animate-laptop.sh
EOF
}

while (($# > 0)); do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        width=*|WIDTH=*)
            TERM_WIDTH="${1#*=}"
            ;;
        --width)
            TERM_WIDTH="${2:?missing value for --width}"
            shift
            ;;
        cell_px=*|CELL_PX=*)
            CELL_PX="${1#*=}"
            ;;
        --cell-px)
            CELL_PX="${2:?missing value for --cell-px}"
            shift
            ;;
        color=*|COLOR=*|line_color=*|LINE_COLOR=*)
            LINE_COLOR="${1#*=}"
            ;;
        --color)
            LINE_COLOR="${2:?missing value for --color}"
            shift
            ;;
        base_color=*|BASE_COLOR=*)
            BASE_COLOR="${1#*=}"
            ;;
        core_color=*|CORE_COLOR=*)
            CORE_COLOR="${1#*=}"
            ;;
        frames=*|FRAMES=*)
            FRAMES="${1#*=}"
            ;;
        --frames)
            FRAMES="${2:?missing value for --frames}"
            shift
            ;;
        delay=*|DELAY=*)
            DELAY="${1#*=}"
            ;;
        --delay)
            DELAY="${2:?missing value for --delay}"
            shift
            ;;
        alpha=*|ALPHA_THRESHOLD=*)
            ALPHA_THRESHOLD="${1#*=}"
            ;;
        \#*)
            LINE_COLOR="$1"
            ;;
        *)
            printf 'error: unknown argument: %s\n' "$1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

if ! command -v magick >/dev/null 2>&1; then
    printf 'error: ImageMagick (magick) is required\n' >&2
    exit 1
fi

if [[ ! -f "$SOURCE" ]]; then
    printf 'error: source image not found: %s\n' "$SOURCE" >&2
    exit 1
fi

if [[ -n "$TERM_WIDTH" ]] && ! [[ "$TERM_WIDTH" =~ ^[1-9][0-9]*$ ]]; then
    printf 'error: width must be a positive integer (got: %s)\n' "$TERM_WIDTH" >&2
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Resize source to match fastfetch terminal width if width= is provided
WORK_SOURCE="$SOURCE"
if [[ -n "$TERM_WIDTH" ]]; then
    TARGET_PX=$((TERM_WIDTH * CELL_PX))
    WORK_SOURCE="$TMP_DIR/scaled.png"
    magick "$SOURCE" -resize "${TARGET_PX}x>" "$WORK_SOURCE"
    ALPHA_THRESHOLD="${ALPHA_THRESHOLD:-26%}"
else
    ALPHA_THRESHOLD="${ALPHA_THRESHOLD:-30%}"
fi

read -r WIDTH HEIGHT < <(magick identify -format '%w %h\n' "$WORK_SOURCE")

# Derive a bright white-tinted hot core from LINE_COLOR unless explicitly set
if [[ -z "$CORE_COLOR" ]]; then
    core_hex="$(magick "xc:${LINE_COLOR}" -fill '#ffffff' -colorize 82 -depth 8 -format '%[hex:u.p{0,0}]' info:)"
    CORE_COLOR="#${core_hex}"
fi

# Extract a crisp binary alpha mask so fine blueprint lines survive GIF's 1-bit transparency
magick "$WORK_SOURCE" -alpha extract -threshold "$ALPHA_THRESHOLD" "$TMP_DIR/alpha.png"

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

DELAY_MS=$((DELAY * 10))
LOOP_MS=$((FRAMES * DELAY_MS))
printf 'created %s (%dx%d, %d frames, %dms/frame, %.2fs loop, color %s)\n' \
    "$OUTPUT" "$WIDTH" "$HEIGHT" "$FRAMES" "$DELAY_MS" "$(awk "BEGIN { printf \"%.2f\", $LOOP_MS / 1000 }")" "$LINE_COLOR"
