#!/usr/bin/env bash
#clip-pin.sh <id>: save a history entry as a permanent pin.
id="$1"; [ -n "$id" ] || exit 1
PINS="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip/pins"
mkdir -p "$PINS"
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
printf '%s\t\n' "$id" | cliphist decode > "$tmp" || exit 1
hash="$(sha1sum "$tmp" | cut -c1-8)"
for f in "$PINS"/*-"$hash".*; do [ -e "$f" ] && exit 0; done   #already pinned
mime="$(file -b --mime-type "$tmp")"
case "$mime" in
  image/jpeg) ext=jpg ;;
  image/*)    ext="${mime#image/}" ;;
  *)          ext=txt ;;
esac
cp "$tmp" "$PINS/$(date +%s)-$hash.$ext"