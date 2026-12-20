#!/usr/bin/env bash
#prints 1 while any playback stream is actually playing (not corked), else 0; one line per change
parent=$PPID
last=""

emit() {
    local n s
    n=$(pactl -f json list sink-inputs 2>/dev/null | jq '[.[] | select(.corked == false)] | length' 2>/dev/null)
    [ -z "$n" ] && n=0
    s=0
    [ "$n" -gt 0 ] && s=1
    if [ "$s" != "$last" ]; then
        echo "$s"
        last="$s"
    fi
}

emit
stdbuf -oL pactl subscribe | while read -r line; do
    kill -0 "$parent" 2>/dev/null || exit 0          #Quickshell is gone: stop, so no orphans pile up
    case "$line" in
        *"sink-input"*) emit ;;
    esac
done