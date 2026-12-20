#!/usr/bin/env bash
#clip-pins.sh: JSON array of pinned entries, newest first
PINS="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip/pins"
mkdir -p "$PINS"
shopt -s nullglob
files=("$PINS"/*)

emit() {                   #name type preview thumb
  jq -nc --arg name "$1" --arg type "$2" --arg preview "$3" --arg thumb "$4" \
    '{name: $name, type: $type, preview: $preview, thumb: $thumb, pinned: true}'
}

for ((i=${#files[@]}-1; i>=0; i--)); do
  p="${files[i]}"; f="$(basename -- "$p")"
  if [[ "$f" == *.txt ]]; then
    prev="$(head -c 400 "$p" | tr '\n\t' '  ' | tr -s ' ' | cut -c1-100)"
    emit "$f" text "$prev" ""
  else
    dims="$(file -b "$p" | grep -oE '[0-9]+ ?x ?[0-9]+' | head -1 | tr -d ' ')"
    emit "$f" image "[[ pinned image ${dims} ]]" "$p"
  fi
done | jq -s -c '.'