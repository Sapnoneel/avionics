#!/usr/bin/env bash
#clip-watch.sh: long-running; keeps text + image clipboard watchers alive
S="$(cd "$(dirname "$0")" && pwd)"

#clear any stray watchers from earlier runs
pkill -f "wl-paste --type (text|image) --watch $S/clip-store.sh" 2>/dev/null

wl-paste --type text --watch "$S/clip-store.sh" &
P1=$!
wl-paste --type image --watch "$S/clip-store.sh" &
P2=$!

trap 'kill $P1 $P2 2>/dev/null; exit 0' TERM INT HUP EXIT
wait