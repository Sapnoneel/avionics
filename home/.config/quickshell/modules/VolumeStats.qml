pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- VOLUME STATS SINGLETON ----------------------------------------
//Watches volume-watch.sh's live output stream (wraps pactl subscribe + wpctl get-volume)
//Exposes volumePercent/isMuted - every module binds to these instead of polling wpctl itself
Singleton {
    id: root

    property int volumePercent: 0
    property bool isMuted: false

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/volume-watch.sh"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                //Each line is "PERCENT MUTED", ex: "55 0" or "55 1"
                let parts = data.trim().split(" ");
                if (parts.length === 2) {
                    root.volumePercent = parseInt(parts[0]) || 0;
                    root.isMuted = parts[1] === "1";
                }
            }
        }
    }
}