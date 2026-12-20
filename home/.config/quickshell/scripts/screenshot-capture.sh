#!/usr/bin/env bash
#Usage: screenshot-capture.sh <full|window|frame>
#   full   = focused monitor
#   window = active window rectangle
#   frame  = focused monitor, used as the freeze-frame for region select (crop happens later)
#Output (last line): SHORT_OK|<mode>|<path> or  SHORT_ERR|<reason>

MODE="$1"
DIR="/tmp/rice-shot"
mkdir -p "$DIR"
OUT="$DIR/shot-$(date +%s%3N).png"

case "$MODE" in
  full|frame)
    MON=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')
    [ -z "$MON" ] && { echo "SHOT_ERR|no focused monitor"; exit 1; }
    grim -o "$MON" "$OUT" || { echo "SHOT_ERR|grim failed"; exit 1; }
    ;;
  window)
    GEOM=$(hyprctl activewindow -j | jq -r 'select(.at != null) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
    [ -z "$GEOM" ] && { echo "SHOT_ERR|no active window"; exit 1; }
    grim -g "$GEOM" "$OUT" || { echo "SHOT_ERR|grim failed"; exit 1; }
    ;;
  *)
    echo "SHOT_ERR|unknown mode: $MODE"; exit 1 ;;
esac

#Only after a successful capture: remove older shots
find "$DIR" -name 'shot-*.png' ! -path "$OUT" -delete

echo "SHOT_OK|$MODE|$OUT"