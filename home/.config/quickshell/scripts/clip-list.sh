#!/usr/bin/env bash
#clip-list.sh [LIMIT]: JSON array of recent clipboard entries, newest first.
LIMIT="${1:-40}"
THUMBS="${XDG_RUNTIME_DIR:-/tmp}/rice-clip/thumbs"
mkdir -p "$THUMBS"

emit() { # id type preview thumb
  jq -nc --arg id "$1" --arg type "$2" --arg preview "$3" --arg thumb "$4" \
    '{id: ($id|tonumber), type: $type, preview: $preview, thumb: $thumb}'
}

cliphist list | head -n "$LIMIT" | while IFS=$'\t' read -r id preview; do
  if [[ "$preview" == "[[ binary data"* ]]; then
    key="$id-$(printf '%s' "$preview" | md5sum | cut -c1-8)"
    thumb="$THUMBS/$key.png"
    if [ ! -s "$thumb" ]; then
      if printf '%s\t\n' "$id" | cliphist decode > "$thumb.tmp" 2>/dev/null; then
        mv "$thumb.tmp" "$thumb"
      else
        rm -f "$thumb.tmp"; thumb=""
      fi
    fi
    emit "$id" image "$preview" "$thumb"
  else
    emit "$id" text "$preview" ""
  fi
done | jq -s -c '.'