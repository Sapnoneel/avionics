#!/usr/bin/env bash
#time-timers.sh - timer / quick-reminder store for the clock panel
#usage: time-timers.sh list
#       time-timers.sh add <seconds> [label] [timer|reminder]
#       time-timers.sh pause|resume|reset|delete <id>
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/timers.json"
mkdir -p "$DIR"
[ -s "$FILE" ] || echo '[]' > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

#serialize writers (the panel, the daemon and a terminal may all call this)
exec 9> "$DIR/.timers.lock"
flock 9

save() {
    local tmp
    tmp="$(mktemp "$DIR/.timers.XXXXXX")" || exit 1
    if jq '.' > "$tmp" && [ -s "$tmp" ]; then
      mv "$tmp" "$FILE"
    else
      rm -f "$tmp"
      die "write failed, file unchanged"
    fi
}

need_id() {
    [ -n "$1" ] || die "missing id"
    jq -e --arg id "$1" 'any(.[]; .id == $id)' "$FILE" > /dev/null || die "no timer with id $1"
}

show() { jq -c --arg id "$1" '.[] | select(.id == $id)' "$FILE"; }

case "${1:-}" in
  list)
    jq -c 'sort_by((if .state == "running" then 0 else 1 end), (.end // 0))' "$FILE"
    ;;
  add)
    secs="${2:-}"; label="${3:-}"; kind="${4:-timer}"
    [[ "$secs" =~ ^[0-9]+$ ]] || die "bad seconds '$secs'"
    secs=$((10#$secs))
    if [ "$secs" -lt 1 ] || [ "$secs" -gt 604800 ]; then die "seconds out of range (1..604800)"; fi
    case "$kind" in timer|reminder) ;; *) die "bad kind '$kind'" ;; esac
    if [ -z "$label" ]; then
      if [ "$kind" = "reminder" ]; then label="Reminder"; else label="Timer"; fi
    fi
    now="$(date +%s)"
    id="$(date +%s%N | cut -c1-13)"
    jq -c --arg id "$id" --arg l "$label" --arg k "$kind" --argjson d "$secs" --argjson e "$((now + secs))" \
       '. + [{id:$id, label:$l, kind:$k, duration:$d, state:"running", end:$e, left:$d}]' "$FILE" | save
    show "$id"
    ;;
  pause)
    id="${2:-}"; need_id "$id"
    now="$(date +%s)"
    jq -c --arg id "$id" --argjson now "$now" \
       'map(if .id == $id and .state == "running" then .state = "paused" | .left = ([.end - $now, 0] | max) | del(.end) else . end)' "$FILE" | save
    show "$id"
    ;;
  resume)
    id="${2:-}"; need_id "$id"
    now="$(date +%s)"
    jq -c --arg id "$id" --argjson now "$now" \
       'map(if .id == $id and .state == "paused" then .state = "running" | .end = ($now + .left) else . end)' "$FILE" | save
    show "$id"
    ;;
  reset)
    id="${2:-}"; need_id "$id"
    now="$(date +%s)"
    jq -c --arg id "$id" --argjson now "$now" \
       'map(if .id == $id then .state = "running" | .end = ($now + .duration) | .left = .duration else . end)' "$FILE" | save
    show "$id"
    ;;
  delete)
    id="${2:-}"; need_id "$id"
    jq -c --arg id "$id" 'map(select(.id != $id))' "$FILE" | save
    echo "deleted $id"
    ;;
  *)
    die "usage: time-timers.sh list | add | pause | resume | reset | delete"
    ;;
esac