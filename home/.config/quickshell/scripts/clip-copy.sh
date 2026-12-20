#!/usr/bin/env bash
# clip-copy.sh <id|pin-name>: put a history entry or a pin back on the clipboard.
arg="$1"; [ -n "$arg" ] || exit 1
PINS="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip/pins"
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
if [[ "$arg" =~ ^[0-9]+$ ]]; then
  printf '%s\t\n' "$arg" | cliphist decode > "$tmp" || exit 1
else
  src="$PINS/$(basename -- "$arg")"
  [ -f "$src" ] || exit 1
  cp "$src" "$tmp"
fi
mime="$(file -b --mime-type "$tmp")"
case "$mime" in
  image/*) wl-copy --type "$mime" < "$tmp" ;;
  *)       wl-copy < "$tmp" ;;
esac
