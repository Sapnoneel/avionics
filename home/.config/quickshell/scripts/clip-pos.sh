#!/usr/bin/env bash
#clip-pos.sh get | set <x> <y>: remember the clipboard panel position
F="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip/position"
mkdir -p "$(dirname "$F")"
case "$1" in
  set) printf '%s %s\n' "$2" "$3" > "$F" ;;
  get) [ -f "$F" ] && cat "$F" ;;
esac