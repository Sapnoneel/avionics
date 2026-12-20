#!/usr/bin/env bash
#Usage: screenshot-export.sh <save|copy> <rendered-png>
MODE="$1"
SRC="$2"
DIR="$HOME/Pictures/Screenshots"

open_folder() {
    #same file manager as the SUPER+E bind (fileManager in hyprland.lua), else xdg-open
    local fm
    fm=$(grep -oP '^\s*local\s+fileManager\s*=\s*"\K[^"]+' "$HOME/.config/hypr/hyprland.lua" 2>/dev/null | head -1)
    if [ -n "$fm" ] && command -v "${fm%% *}" >/dev/null 2>&1; then
      $fm "$1" >/dev/null 2>&1 &
    else
      xdg-open "$1" >/dev/null 2>&1 &
    fi
}

[ -f "$SRC" ] || { echo "missing source file: $SRC"; exit 1; }

case "$MODE" in
  save)
    mkdir -p "$DIR"
    NAME="screenshot-$(date +%Y%m%d-%H%M%S).png"
    DEST="$DIR/$NAME"
    mv "$SRC" "$DEST" || { notify-send -a "Screenshot" -u critical "Save failed" "$DEST"; exit 1; }
    #-w waits for the toast; prints the action key if "Open folder" is clicked
    ACTION=$(notify-send -a "Screenshot" -i "$DEST" -A "open=Open folder" -w "Screenshot saved" "$NAME")
    [ "$ACTION" = "open" ] && open_folder "$DIR"
    ;;
  copy)
    if wl-copy --type image/png < "$SRC"; then
      rm -f "$SRC"
      notify-send -a "Screenshot" "Screenshot copied" "Image is in the clipboard"
    else
      rm -f "$SRC"
      notify-send -a "Screenshot" -u critical "Copy failed" "wl-copy returned an error"
      exit 1
    fi
    ;;
  *)
    echo "unknown mode: $MODE"; exit 1 ;;
esac