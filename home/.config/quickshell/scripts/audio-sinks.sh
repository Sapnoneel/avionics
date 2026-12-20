#!/usr/bin/env bash
#--- AUDIO SINKS ----------------------------------------------------------
#  audio-sinks.sh list        -> JSON [{name, desc, state, def, kind}]  (kind: bt | hdmi | spk)
#  audio-sinks.sh set <name>  -> make <name> the default sink and move playing streams onto it
case "$1" in
    list)
        def=$(pactl get-default-sink 2>/dev/null)
        pactl -f json list sinks 2>/dev/null | jq -c --arg d "$def" '
            [ .[] | {
                name: .name,
                desc: .description,
                state: .state,
                def: (.name == $d),
                kind: (if (.name | test("^bluez")) then "bt"
                       elif (.name | test("hdmi"; "i")) then "hdmi"
                       else "spk" end)
            } ]'
        ;;
    set)
        [ -n "$2" ] || exit 1
        pactl set-default-sink "$2" || exit 1
        pactl list short sink-inputs | cut -f1 | while read -r id; do
            pactl move-sink-input "$id" "$2" 2>/dev/null
        done
        ;;
esac