#!/usr/bin/env bash
#time-alarms.sh - alarm store for the clock panel
#usage: time-alarms.sh list
#       time-alarms.sh add <HH:MM> [label] [days]       days: "" = once, or ex: 1,2,3,4,5 (0=Sun .. 6=Sat)
#       time-alarms.sh update <id> <HH:MM> [label] [days]
#       time-alarms.sh set <id> on|off
#       time-alarms.sh delete <id>
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/alarms.json"
mkdir -p "$DIR"
[ -s "$FILE" ] || echo '[]' > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

#serialize writers (the panel, the daemon and a terminal may all call this)
exec 9> "$DIR/.alarms.lock"
flock 9

save() {
    local tmp
    tmp="$(mktemp "$DIR/.alarms.XXXXXX")" || exit 1
    if jq '.' > "$tmp" && [ -s "$tmp" ]; then
      mv "$tmp" "$FILE"
    else
      rm -f "$tmp"
      die "write failed, file unchanged"
    fi
}

need_id() {
    [ -n "$1" ] || die "missing id"
    jq -e --arg id "$1" 'any(.[]; .id == $id)' "$FILE" > /dev/null || die "no alarm with id $1"
}

show() { jq -c --arg id "$1" '.[] | select(.id == $id)' "$FILE"; }

#args: time days
check_fields() {
    [[ "$1" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || die "bad time '$1' (want HH:MM)"
    [[ "$2" =~ ^([0-6](,[0-6])*)?$ ]] || die "bad days '$2' (want empty, or ex: 1,2,3,4,5 with 0=Sun)"
}

#next date a one-shot alarm at HH:MM will ring: today if still ahead, else tomorrow
once_date() {
    if [[ "$1" > "$(date +%H:%M)" ]]; then date +%F; else date -d tomorrow +%F; fi
}

days_json() {
    jq -cn --arg d "$1" 'if $d == "" then [] else ($d | split(",") | map(tonumber) | unique) end'
}

case "${1:-}" in
  list)
    jq -c 'sort_by(.time)' "$FILE"
    ;;
  add)
    time="${2:-}"; label="${3:-}"; days="${4:-}"
    check_fields "$time" "$days"
    [ -n "$label" ] || label="Alarm"
    dj="$(days_json "$days")"
    if [ -z "$days" ]; then date="$(once_date "$time")"; else date=""; fi
    id="$(date +%s%N | cut -c1-13)"
    jq -c --arg id "$id" --arg t "$time" --arg l "$label" --argjson days "$dj" --arg date "$date" \
       '. + [{id:$id, time:$t, label:$l, days:$days, date:$date, enabled:true}]' "$FILE" | save
    show "$id"
    ;;
  update)
    id="${2:-}"; time="${3:-}"; label="${4:-}"; days="${5:-}"
    need_id "$id"
    check_fields "$time" "$days"
    [ -n "$label" ] || label="Alarm"
    dj="$(days_json "$days")"
    if [ -z "$days" ]; then date="$(once_date "$time")"; else date=""; fi
    jq -c --arg id "$id" --arg t "$time" --arg l "$label" --argjson days "$dj" --arg date "$date" \
       'map(if .id == $id then .time = $t | .label = $l | .days = $days | .date = $date | .enabled = true else . end)' "$FILE" | save
    show "$id"
    ;;
  set)
    id="${2:-}"; state="${3:-}"
    need_id "$id"
    case "$state" in on|off) ;; *) die "bad state '$state' (on|off)" ;; esac
    if [ "$state" = "on" ]; then
      t="$(jq -r --arg id "$id" '.[] | select(.id == $id) | .time' "$FILE")"
      date="$(once_date "$t")"
      jq -c --arg id "$id" --arg date "$date" \
         'map(if .id == $id then .enabled = true | .date = (if (.days | length) == 0 then $date else "" end) else . end)' "$FILE" | save
    else
      jq -c --arg id "$id" 'map(if .id == $id then .enabled = false else . end)' "$FILE" | save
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
    die "usage: time-alarms.sh list | add | update | set | delete"
    ;;
esac