#!/usr/bin/env bash
#clip-delete.sh <id>: remove one history entry (and its cached thumbnail)
id="$1"; [ -n "$id" ] || exit 1
printf '%s\t\n' "$id" | cliphist delete
rm -f "${XDG_RUNTIME_DIR:-/tmp}/rice-clip/thumbs/$id-"*.png