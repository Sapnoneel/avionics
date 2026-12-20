#!/usr/bin/env bash
#time-pomodoro.sh - pomodoro state machine for the clock panel
#usage: time-pomodoro.sh get
#       time-pomodoro.sh start | pause | resume | skip | reset
#       time-pomodoro.sh finish         (daemon: the running phase has ended)
#       time-pomodoro.sh config <focus_min> <short_min> <long_min> <every> on|off
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/pomodoro.json"
DEFAULT='{"state":"stopped","phase":"focus","left":1500,"total":1500,"sessions":0,"focus_min":25,"short_min":5,"long_min":15,"every":4,"auto":true}'
mkdir -p "$DIR"
[ -s "$FILE" ] || echo "$DEFAULT" > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

#serialize writers (panel, daemon and terminal)
exec 9> "$DIR/.pomodoro.lock"
flock 9

save() {
    local tmp
    tmp="$(mktemp "$DIR/.pomodoro.XXXXXX")" || exit 1
    if jq '.' > "$tmp" && [ -s "$tmp" ]; then
      mv "$tmp" "$FILE"
    else
      rm -f "$tmp"
      die "write failed, file unchanged"
    fi
}

DEFS='
def plen: (if .phase == "focus" then .focus_min elif .phase == "short" then .short_min else .long_min end) * 60;
def advance($count; $now):
  (if .phase == "focus"
   then (if $count then .sessions += 1 else . end)
        | .phase = (if $count and ((.sessions % .every) == 0) then "long" else "short" end)
    else .phase = "focus" end)
   | .total = plen
   | .left = plen
   | if .auto then .state = "running" | .end = ($now + plen) else .state = "stopped" | del(.end) end;
'

#apply <jq filter>: runs it on the state file with $now and prints the new state
apply() {
    local now
    now="$(date +%s)"
    jq -c --argjson now "$now" "$DEFS $1" "$FILE" | save
    jq -c '.' "$FILE"
}

case "${1:-}" in
  get)
    jq -c '.' "$FILE"
    ;;
  start)
    apply 'if .state == "stopped" then .state = "running" | .total = plen | .end = ($now + .left) else . end'
    ;;
  pause)
    apply 'if .state == "running" then .state = "paused" | .left = ([.end - $now, 0] | max) | del(.end) else . end'
    ;;
  resume)
    apply 'if .state == "paused" then .state = "running" | .end = ($now + .left) else . end'
    ;;
  skip)
    apply '. as $old | advance(false; $now) | if ($old.state == "running" and .auto) then . else .state = "stopped" | del(.end) end'
    ;;
  finish)
    apply 'if .state == "running" and .end <= $now then advance(true; $now) else . end'
    ;;
  reset)
    apply '.state = "stopped" | .phase = "focus" | .sessions = 0 | .left = plen | .total = plen | del(.end)'
    ;;
  config)
    f="${2:-}"; s="${3:-}"; l="${4:-}"; e="${5:-}"; a="${6:-}"
    for v in "$f" "$s" "$l" "$e"; do
      [[ "$v" =~ ^[0-9]+$ ]] || die "bad number '$v'"
    done
    f=$((10#$f)); s=$((10#$s)); l=$((10#$l)); e=$((10#$e))
    if [ "$f" -lt 1 ] || [ "$f" -gt 180 ]; then die "focus minutes out of range (1..180)"; fi
    if [ "$s" -lt 1 ] || [ "$s" -gt 60 ]; then die "short break minutes out of range (1..60)"; fi
    if [ "$l" -lt 1 ] || [ "$l" -gt 120 ]; then die "long break minutes out of range (1..120)"; fi
    if [ "$e" -lt 1 ] || [ "$e" -gt 12 ]; then die "sessions before long break out of range (1..12)"; fi
    case "$a" in on) auto=true ;; off) auto=false ;; *) die "bad auto '$a' (on|off)" ;; esac
    now="$(date +%s)"
    jq -c --argjson f "$f" --argjson s "$s" --argjson l "$l" --argjson e "$e" --argjson auto "$auto" --argjson now "$now" \
       "$DEFS"' .focus_min = $f | .short_min = $s | .long_min = $l | .every = $e | .auto = $auto
                | if .state == "stopped" then .left = plen | .total = plen else . end' "$FILE" | save
    jq -c '.' "$FILE"
    ;;
  *)
    die "usage: time-pomodoro.sh get | start | pause | resume | skip | reset | finish | config"
    ;;
esac