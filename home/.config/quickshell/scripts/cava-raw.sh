#!/usr/bin/env bash
#--- RAW CAVA STREAM ------------------------------------------
#Unlike the older cava.sh, this does no formatting - just dynamic sink detection (same as before) piped straight into cava, emitting one line per frame:
#N concatenated digits (0-8), one per bar, per cava.conf's ASCII settings.
BASE_CONFIG="$HOME/.config/quickshell/cava.conf"
TEMP_CONFIG="/tmp/qquickshell-cava-runtime.conf"

DEFAULT_SINK=$(pactl get-default-sink 2>/dev/null)
if [ -n "$DEFAULT_SINK" ]; then
    SOURCE="${DEFAULT_SINK}.monitor"
else
    SOURCE=""
fi

if [ -n "$SOURCE" ]; then
    sed "s|^source = .*|source = ${SOURCE}|" "$BASE_CONFIG" > "$TEMP_CONFIG"
else
    sed "/^source = /d" "$BASE_CONFIG" > "$TEMP_CONFIG"
fi

exec cava -p "$TEMP_CONFIG"