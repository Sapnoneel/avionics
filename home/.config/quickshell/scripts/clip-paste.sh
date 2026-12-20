#!/usr/bin/env bash
#clip-paste.sh <id|pin-name> [window-class]
#Copies the entry, then sends the paste shortcut to the focused window: Ctrl+Shift+V for terminals, Ctrl+V for evrything else
arg="$1"; class="${2,,}"
[ -n "$arg" ] || exit 1
D="$(cd "$(dirname "$0")" && pwd)"
"$D/clip-copy.sh" "$arg" || exit 1
sleep 0.15
case "$class" in
  kitty|alacritty|foot|footclient|ghostty|wezterm|org.wezfurlong.wezterm|konsole|xterm|urxvt|st|st-256color|terminator|tilix|org.gnome.terminal|gnome-terminal*|xfce4-terminal)
    wtype -M ctrl -M shift v -m shift -m ctrl ;;
  *)
    wtype -M ctrl v -m ctrl ;;
esac