#!/usr/bin/env bash

~/.config/fastfetch/art/animate-laptop.sh BASE_COLOR='{{ colors.primary.default.hex | set_lightness: 30 | set_saturation: 20 }}' LINE_COLOR='{{ colors.primary.default.hex | set_lightness: 50 | set_saturation: 100 }}' FRAMES=30 DELAY=5 WIDTH=40 CELL_PX=10
