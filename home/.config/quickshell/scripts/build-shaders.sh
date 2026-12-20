#!/bin/sh
#Compiles every modules/shaders/*.frag into .frag.qsb (Qt Shader Tools)
cd "$HOME/.config/quickshell/modules/shaders" || exit 1
for f in *.frag; do
    [ -e "$f" ] || continue
    /usr/lib/qt6/bin/qsb --qt6 -o "$f.qsb" "$f" && echo "built $f.qsb"
done