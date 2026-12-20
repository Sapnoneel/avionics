pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- BRIGHTNESS STATS SINGLETON -----------------------------------------------
//Wraps brightness-watch.sh (inotify on the backlight + brightnessctl -e4 -n2 -m)
//Exposes brightnessPercent (perceptual 0-100, same curve as the hotkeys)
Singleton {
    id: root

    property int brightnessPercent: 0

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/brightness-watch.sh"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                let v = parseInt(data.trim());
                if (!isNaN(v)) root.brightnessPercent = v;
            }
        }
    }
}