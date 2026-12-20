#!/usr/bin/env bash
#clip-wipe.sh [--all]: clear clipboard history (pins are kept unless --all)
cliphist wipe
rm -rf "${XDG_RUNTIME_DIR:-/tmp}/rice-clip/thumbs"
if [ "$1" = "--all" ]; then
  rm -f "${XDG_STATE_HOME:-HOME/.local/state}/rice-clip/pins/"*
fi