pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- SCREEN SHARE STATS SINGLETON ------------------------------------------
//Watches screenshare-watch.sh's live output stream (pw-dump+jq polling for active xdg-desktop-portal screencast nodes)
//rawCount includes own OBS screencast whenever OBS is open (confirmed: held open the whole time OBS runs with its Screen Capture source, not just while recording) -
//so extraSharing subtracts 1 whenever ObsStats.obsConnected is true to isolate other apps' screen shares from own
Singleton {
    id: root

    property int rawCount: 0
    property bool extraSharing: rawCount > (ObsStats.obsConnected ? 1 : 0)

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/screenshare-watch.sh"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim();
                if (line.startsWith("SCREENCAST_COUNT|")) {
                    root.rawCount = parseInt(line.split("|")[1]) || 0;
                }
            }
        }
    }
}