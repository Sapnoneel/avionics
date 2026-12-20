#!/usr/bin/env bash
#time-settings.sh - alert settings for the clock stack (read by time_alert.py on ever alert)
#usage: time-settings.sh get
#       time-settings.sh set <key> <values>
#keys: snooze_min (1..30)  sound_max_s (10..300)  sound_enabled (on|off)
#      sound_file / notice_file (a .oga/.ogg/.wav under /usr/share/sounds/)
set -u

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/rice-time"
FILE="$DIR/settings.json"
DEFAULTS='{"snooze_min":5,"sound_enabled":true,"sound_file":"/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga","sound_max_s":60,"alert_max_s":600,"notice_file":"/usr/share/sounds/freedesktop/stereo/complete.oga"}'
mkdir -p "$DIR"
[ -s "$FILE" ] || echo '{}' > "$FILE"

die() { echo "error: $*" >&2; exit 1; }

exec 9> "$DIR/.settings.lock"
flock 9

save() {
    local tmp
    tmp="$(mktemp "$DIR/.settings.XXXXXX")" || exit 1
    if jq '.' > "$tmp" && [ -s "$tmp" ]; then
      mv "$tmp" "$FILE"
    else
      rm -f "$tmp"
      die "write failed, file unchanged"
    fi
}

show() { jq -c --argjson d "$DEFAULTS" '$d + .' "$FILE"; }

case "${1:-}" in
  get)
    show
    ;;
  set)
    key="${2:-}"; val="${3:-}"
    case "$key" in
      snooze_min|sound_max_s)
        [[ "$val" =~ ^[0-9]+$ ]] || die "bad number '$val'"
        val=$((10#$val))
        if [ "$key" = "snooze_min" ]; then lo=1; hi=30; else lo=10; hi=300; fi
        if [ "$val" -lt "$lo" ] || [ "$val" -gt "$hi" ]; then die "$key out of range ($lo..$hi)"; fi
        jq -c --arg k "$key" --argjson v "$val" '.[$k] = $v' "$FILE" | save
        ;;
      sound_enabled)
        case "$val" in on) b=true ;; off) b=false ;; *) die "bad value '$val' (on|off)" ;; esac
        jq -c --argjson v "$b" '.sound_enabled = $v' "$FILE" | save
        ;;
      sound_file|notice_file)
        case "$val" in
          /usr/share/sounds/*.oga|/usr/share/sounds/*.ogg|/usr/share/sounds/*.wav) ;;
          *) die "sound must be a .oga/.ogg/.wav file under /usr/share/sounds/" ;;
        esac
        case "$val" in *..*) die "bad path" ;; esac
        [ -f "$val" ] || die "no such file '$val'"
        jq -c --arg k "$key" --arg v "$val" '.[$k] = $v' "$FILE" | save
        ;;
      *)
        die "unknown key '$key'"
        ;;
    esac
    show
    ;;
  *)
    die "usage: time-settings.sh get | set <key> <value>"
    ;;
esac