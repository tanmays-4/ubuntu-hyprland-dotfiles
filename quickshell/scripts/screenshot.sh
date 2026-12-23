#!/bin/sh
# usage: screenshot.sh [area]
# Saves to /tmp (emptied on every restart) and copies to the clipboard.
DIR="/tmp/screenshots-$USER"
mkdir -p "$DIR"
FILE="$DIR/shot-$(date +%Y-%m-%d_%H-%M-%S).png"

if [ "$1" = "area" ]; then
    GEO=$(slurp) || exit 0            # Esc / right-click cancels
    grim -g "$GEO" "$FILE"
else
    grim "$FILE"
fi || { notify-send -u critical "Screenshot failed" "grim couldn't capture the screen"; exit 1; }

wl-copy --type image/png < "$FILE"
notify-send -a Screenshot -i "$FILE" "Screenshot copied" "Paste with Ctrl+V · kept until restart"
