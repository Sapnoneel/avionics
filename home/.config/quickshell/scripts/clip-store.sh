#!/usr/bin/env bash
#clip-store.sh: called by 'wl-paste --watch'; clipboard content arrives on stdin
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip"
FLAG="$STATE/private"
mkdir -p "$STATE"

#private mode: record nothing until it expires (a legacy/invalid flag counts as expired)
if [ -e "$FLAG" ]; then
  exp="$(cat "$FLAG" 2>/dev/null)"
  if [[ "$exp" =~ ^[0-9]+$ ]] && [ "$(date +%s)" -lt "$exp" ]; then
    exit 0
  fi
  rm -f "$FLAG"
fi

#password-manager hint: record nothing
if wl-paste --list-types 2>/dev/null | grep -qi 'x-kde-passwordManagerHint'; then
  exit 0
fi

exec cliphist -max-items 200 store