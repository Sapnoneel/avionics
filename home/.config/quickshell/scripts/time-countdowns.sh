#!/usr/bin/env bash
#time-countdowns.sh - countdown store for the clock panel
#usage: time-countdowns.sh list
#       time-countdowns.sh add <label> <YYYY-MM-DD> [HH:MM]
#       time-countdowns.sh update <id> <label> <YYYY-MM-DD> [HH:MM]
#       time-countdowns.sh pin <id> on|off      (only one countdown can be pinned)
#       time-countdowns.sh delete <id>
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/countdowns.json"
mkdir -p "$DIR"
[ -s "$FILE" ] || echo '[]' > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

#serialize writers
exec 9> "$DIR/.countdowns.lock"
flock 9

save() {
    local tmp
    tmp="$(mktemp "$DIR/.countdowns.XXXXXX")" || exit 1
    if jq '.' > "$tmp" && [ -s "$tmp" ]; then
      mv "$tmp" "$FILE"
    else
      rm -f "$tmp"
      die "write failed, file unchanged"
    fi
}

need_id() {
    [ -n "$1" ] || die "missing id"
    jq -e --arg id "$1" 'any(.[]; .id == $id)' "$FILE" > /dev/null || die "no countdown with id $1"
}

show() { jq -c --arg id "$1" '.[] | select(.id == $id)' "$FILE"; }

#args: label date time
check_fields() {
    [ -n "$1" ] || die "empty label"
    [[ "$2" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "bad date '$2' (want YYYY-MM-DD)"
    [ "$(date -d "$2" +%F 2>/dev/null)" = "$2" ] || die "date '$2' does not exist"
    [[ "$3" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || die "bad time '$3' (want HH:MM)"
}

case "${1:-}" in
  list)
    jq -c 'sort_by(.date, .time)' "$FILE"
    ;;
  add)
    label="${2:-}"; date="${3:-}"; time="${4:-}"
    [ -n "$time" ] || time="00:00"
    check_fields "$label" "$date" "$time"
    id="$(date +%s%N | cut -c1-13)"
    jq -c --arg id "$id" --arg l "$label" --arg d "$date" --arg t "$time" \
       '. + [{id:$id, label:$l, date:$d, time:$t, pinned:false}]' "$FILE" | save
    show "$id"
    ;;
  update)
    id="${2:-}"; label="${3:-}"; date="${4:-}"; time="${5:-}"
    need_id "$id"
    [ -n "$time" ] || time="00:00"
    check_fields "$label" "$date" "$time"
    jq -c --arg id "$id" --arg l "$label" --arg d "$date" --arg t "$time" \
       'map(if .id == $id then .label = $l | .date = $d | .time = $t else . end)' "$FILE" | save
    show "$id"
    ;;
  pin)
    id="${2:-}"; state="${3:-}"
    need_id "$id"
    case "$state" in on|off) ;; *) die "bad state '$state' (on|off)" ;; esac
    if [ "$state" = "on" ]; then
      jq -c --arg id "$id" 'map(.pinned = (.id == $id))' "$FILE" | save
    else
      jq -c --arg id "$id" 'map(if .id == $id then .pinned = false else . end)' "$FILE" | save
    fi
    show "$id"
    ;;
  delete)
    id="${2:-}"
    need_id "$id"
    jq -c --arg id "$id" 'map(select(.id != $id))' "$FILE" | save
    echo "deleted $id"
    ;;
  *)
    die "usage: time-countdowns.sh list | add | update | pin | delete"
    ;;
esac