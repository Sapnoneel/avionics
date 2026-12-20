#!/usr/bin/env bash
#clip-unpin.sh <pin-name>: remove a pin.
name="$(basename -- "$1")"; [ -n "$name" ] || exit 1
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/rice-clip/pins/$name"