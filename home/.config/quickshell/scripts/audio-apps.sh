#!/usr/bin/env bash
#--- AUDIO APPS --------------------------------------------------------------------------
#  audio-apps.sh list               -> JSON [{id, app, vol, mute, corked}]  (vol = loudest channel, percent)
#  audio-apps.sh volume <id> <pct>  -> set one app stream's volume
#  audio-apps.sh mute <id> <0|1>    -> mute / unmute one app stream
case "$1" in
    list)
        pactl -f json list sink-inputs 2>/dev/null | jq -c '
            [ .[] | {
                id: .index,
                app: (.properties["application.name"] // .properties["media.name"] // "stream"),
                vol: ((([.volume[].value] | max) * 100 / 65536) | round),
                mute: .mute,
                corked: .corked
            } ]'
        ;;
    volume)
        [ -n "$2" ] && [ -n "$3" ] || exit 1
        pactl set-sink-input-volume "$2" "$3%"
        ;;
    mute)
        [ -n "$2" ] && [ -n "$3" ] || exit 1
        pactl set-sink-input-mute "$2" "$3"
        ;;
esac