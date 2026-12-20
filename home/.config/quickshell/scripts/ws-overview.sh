#!/usr/bin/env bash
#--- WORKSPACE OVERVIEW -------------------------------------------------------
#  ws-overview.sh list                 -> JSON [{address, class, title, ws}]  (normal workspaces only)
#  ws-overview.sh move <0xaddr> <ws>   -> move that window to workspace <ws>, without following it
#  ws-overview.sh goto <ws>            -> switch to workspce <ws>
#  ws-overview.sh focus <0xaddr>       -> focus that window
#Inputs are validated because they end up inside a Lua string passed to `hyprctl eval`
addr_ok() { [[ "$1" =~ ^0x[0-9a-fA-F]+$ ]]; }
ws_ok() { [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ]; }

case "$1" in
    list)
        hyprctl clients -j 2>/dev/null | jq -c '
            [ .[] | select(.workspace.id > 0)
                  | {address, class, title, ws: .workspace.id} ] | sort_by(.ws)'
        ;;
    move)
        addr_ok "$2" && ws_ok "$3" || exit 1
        hyprctl eval "hl.dispatch(hl.dsp.window.move({ workspace = $3, follow = false, window = \"address:$2\" }))"
        ;;
    goto)
        ws_ok "$2" || exit 1
        hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = $2 }))"
        ;;
    focus)
        addr_ok "$2" || exit 1
        hyprctl eval "hl.dispatch(hl.dsp.focus({ window = \"address:$2\" }))"
        ;;
esac