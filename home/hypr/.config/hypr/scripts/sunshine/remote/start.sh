#!/usr/bin/env bash

FILE="$HOME/.config/hypr/conf/monitors/eDP.lua"
SCALE=1.5

sed -i -E "s/^(local scale = )[0-9.]+/\1${SCALE}/" "$FILE"
