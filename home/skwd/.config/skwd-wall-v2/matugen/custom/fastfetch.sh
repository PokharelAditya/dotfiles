#!/usr/bin/env bash

~/.config/fastfetch/art/animate-laptop.sh BASE_COLOR='{{ colors.primary.default.hex | set_lightness: 20 | set_saturation: 30 }}' COLOR='{{ colors.primary.default.hex | set_lightness: 40 | set_saturation: 50 }}' CORE_COLOR='{{ colors.primary.default.hex | set_lightness: 60 | set_saturation: 70 }}' FRAMES=30 DELAY=5 WIDTH=40 CELL_PX=10
