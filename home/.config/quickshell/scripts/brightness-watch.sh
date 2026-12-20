#!/usr/bin/env bash
#Emits the perceptual brightness percent (same -e4 curve as the hotkeys) on startup and on every change

dev=$(ls /sys/class/backlight | head -1)
file="/sys/class/backlight/$dev/actual_brightness"

emit() {
    brightnessctl -e4 -n2 -m | cut -d, -f4 | tr -d '%'
}

emit

inotifywait -m -q -e modify "$file" | while read -r _; do
    emit
done