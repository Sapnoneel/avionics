#!/usr/bin/env bash

#--- BASE CONFIG ----------------------------------------
#cava.conf still holds all the visual/smoothing settings (bars, framerate, monstercat, etc)
#Only the [input] source line gets overridden dynamically below, so this file no longer needs manual updates when you switch audio output
BASE_CONFIG="$HOME/.config/quickshell/cava.conf"
TEMP_CONFIG="/tmp/avionics-cava-runtime.conf"

#--- DYNAMIC SOURCE DETECTION ----------------------------
#Ask PipeWire what the current default output device is, then listen to *that* device's monitor (i.e. "what's playing on it") rather than a hardcoded device name
#Falls back to cava's own auto-detection if this ever returns empty, instead of failing silently
DEFAULT_SINK=$(pactl get-default-sink 2>/dev/null)

if [ -n "$DEFAULT_SINK" ]; then
    SOURCE="${DEFAULT_SINK}.monitor"
else
    SOURCE=""
fi

#--- BUILD RUNTIME CONFIG ------------------------------------
#Copy the base config, then replace (or insert, if missing) the "source =" line under [input] with the detected value
#If detection failed, drop the source line entirely so cava uses its own built-in default-device auto-detection
if [ -n "$SOURCE" ]; then
    sed "s|^source = .*|source = ${SOURCE}|" "$BASE_CONFIG" > "$TEMP_CONFIG"
else
    sed "/^source = /d" "$BASE_CONFIG" > "$TEMP_CONFIG"
fi

cava -p "$TEMP_CONFIG" | while IFS= read -r line; do
    line="${line// /}"

    output=""

    for ((i=0; i<${#line}; i++)); do
        level="${line:i:1}"

        case "$level" in
            0) width=0 ;;
            1) width=1 ;;
            2) width=1 ;;
            3) width=3 ;;
            4) width=3 ;;
            5) width=5 ;;
            6) width=5 ;;
            7) width=7 ;;
            8) width=7 ;;
            *) width=0 ;;
        esac

        left=$(( (9 - width) / 2 ))
        right=$(( 9 - width - left ))

        line_out=""

        for ((j=0; j<left; j++)); do
            line_out+=" "
        done

        for ((j=0; j<width; j++)); do
            line_out+="█"
        done

        for ((j=0; j<right; j++)); do
            line_out+=" "
        done

        output+="${line_out}"$'\n'
    done

    output="${output%$'\n'}"

    output="${output//\\/\\\\}"
    output="${output//\"/\\\"}"
    output="${output//$'\n'/\\n}"

    printf '{"text":"%s","tooltip":"Music visualizer - click for controls"}\n' "$output"
done
