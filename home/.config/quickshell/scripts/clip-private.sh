#!/usr/bin/env bash
#clip-private.sh [minutes]|off|toggle|status
#Private mode pauses recording and auto-expires (default 2 minutes); the flag file holdds the expiry time
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip"
FLAG="$STATE/private"
MINUTES_DEFAULT=2
mkdir -p "$STATE"

left() {         #seconds of private mode remaining; 0 if off or expired
  [ -e "$FLAG" ] || { echo 0; return; }
  exp="$(cat "$FLAG" 2>/dev/null)"
  if [[ "$exp" =~ ^[0-9]+$ ]]; then
    now="$(date +%s)"
    if [ "$exp" -gt "$now" ]; then echo $((exp - now)); return; fi
  fi
  rm -f "$FLAG"
  echo 0
}

start() { echo $(( $(date +%s) + ${1:-$MINUTES_DEFAULT} * 60 )) > "$FLAG"; }

case "$1" in
  on)     start "$2" ;;
  off)    rm -f "$FLAG" ;;
  toggle) if [ "$(left)" -gt 0 ]; then rm -f "$FLAG"; else start "$2"; fi ;;
esac

l="$(left)"
if [ "$l" -gt 0 ]; then echo "private $l"; else echo "recording"; fi