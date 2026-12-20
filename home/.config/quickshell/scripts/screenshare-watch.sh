#!/usr/bin/env bash
while true; do
    count=$(pw-dump | jq '[.[] | select(.type=="PipeWire:Interface:Node") | select(.info.props."node.name"=="xdg-desktop-portal-hyprland") | select(.info.props."media.class"=="Video/Source")] | length')
    echo "SCREENCAST_COUNT|$count"
    sleep 3
done