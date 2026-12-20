#!/usr/bin/env bash
#Watches the PipeWire default sink for volume/mute changes and emits a clean "PERCENT MUTED" line on every real change (ex: "55 0" or "55 1")
#Filters out sink-input/client/card noise - only reacts to master sink changes
#Never hardcodes a sink ID - always resolves @DEFAULT_AUDIO_SINK@ fresh, same alias the existing hyprland.lua hotkey binds already use

emit() {
    local raw frac muted percent
    raw=$(wpctl get-volume @DEFAULT_AUDIO_SINK@)

    #raw is "Volume: 0.55" or "Volume: 0.55 [MUTED]"
    frac=$(echo "$raw" | grep -oP '[\d.]+' | head -1)

    if [[ "$raw" == *"[MUTED]"* ]]; then
        muted=1
    else
        muted=0
    fi

    percent=$(awk -v f="$frac" 'BEGIN { printf "%d", f * 100 }')
    echo "$percent $muted"
}

#Emit once immediately so the QML side has a real value before the first change event
emit

#React only to real master-volume sink changes, ignore everything else pactl reports
pactl subscribe | while read -r line; do
    if [[ "$line" == "Event 'change' on sink #"* ]]; then
        emit
    fi
done