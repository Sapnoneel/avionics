#!/usr/bin/env bash
#time-events.sh - event store for the clock/calendar panel
#usage: time-events.sh list
#       time-events,sh add <date> <time> <title> <note> [remind_min] [repeat]
#       time-events.sh update <id> <date> <time> <title> <note> [remind_min] [repeat]
#       time-events.sh delete <id>
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/events.json"
mkdir -p "$DIR"
[ -s "$FILE" ] || echo '[]' > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

# args: date time title remind repeat
check_fields() {
  [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "bad date '$1' (want YYYY-MM-DD)"
  [ "$(date -d "$1" +%F 2>/dev/null)" = "$1" ] || die "date '$1' does not exist"
  [[ -z "$2" || "$2" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || die "bad time '$2' (want HH:MM or empty)"
  [ -n "$3" ] || die "empty title"
  [[ "$4" =~ ^(-1|[0-9]+)$ ]] || die "bad remind '$4' (minutes, -1 = none)"
  case "$5" in none|daily|weekly|monthly|yearly) ;; *) die "bad repeat '$5'" ;; esac
}

#reads new JSON on stdin, replaces the file atomically (never writes empty output)
save() {
  local tmp
  tmp="$(mktemp "$DIR/.events.XXXXXX")" || exit 1
  if jq '.' > "$tmp" && [ -s "$tmp" ]; then
    mv "$tmp" "$FILE"
  else
    rm -f "$tmp"
    die "write failed, file unchanged"
  fi
}

case "${1:-}" in
  list)
    jq -c 'sort_by(.date, .time)' "$FILE"
    ;;
  add)
    date="${2:-}"; time="${3:-}"; title="${4:-}"; note="${5:-}"; remind="${6:--1}"; repeat="${7:-none}"
    check_fields "$date" "$time" "$title" "$remind" "$repeat"
    [ "$remind" = "-1" ] || remind=$((10#$remind))
    id="$(date +%s%N | cut -c1-13)"
    jq -c --arg id "$id" --arg d "$date" --arg t "$time" --arg ti "$title" --arg n "$note" \
       --argjson r "$remind" --arg rp "$repeat" \
       '. + [{id:$id, date:$d, time:$t, title:$ti, note:$n, remind:$r, repeat:$rp}]' "$FILE" | save
    jq -c --arg id "$id" '.[] | select(.id == $id)' "$FILE"
    ;;
  update)
    id="${2:-}"; date="${3:-}"; time="${4:-}"; title="${5:-}"; note="${6:-}"; remind="${7:--1}"; repeat="${8:-none}"
    [ -n "$id" ] || die "missing id"
    jq -e --arg id "$id" 'any(.[]; .id == $id)' "$FILE" > /dev/null || die "no event with id $id"
    check_fields "$date" "$time" "$title" "$remind" "$repeat"
    [ "$remind" = "-1" ] || remind=$((10#$remind))
    jq -c --arg id "$id" --arg d "$date" --arg t "$time" --arg ti "$title" --arg n "$note" \
       --argjson r "$remind" --arg rp "$repeat" \
       'map(if .id == $id then .date=$d | .time=$t | .title=$ti | .note=$n | .remind=$r | .repeat=$rp else . end)' "$FILE" | save
    jq -c --arg id "$id" '.[] | select(.id == $id)' "$FILE"
    ;;
  delete)
    id="${2:-}"
    [ -n "$id" ] || die "missing id"
    jq -e --arg id "$id" 'any(.[]; .id == $id)' "$FILE" > /dev/null || die "no event with id $id"
    jq -c --arg id "$id" 'map(select(.id != $id))' "$FILE" | save
    echo "deleted $id"
    ;;
  *)
    die "usage: time-events.sh list | add | update | delete"
    ;;
esac