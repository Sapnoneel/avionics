import Quickshell
import Quickshell.Io
import QtQuick

//--- TIME DAEMON LAUNCHER ------------------------------------------------
//Keeps time-daemon.py running for the whole session
Scope {
    id: root
    property bool ready: false

    Process {
        id: daemon
        running: true
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/time-daemon.py", "run"]
        stdout: SplitParser {
            onRead: (line) => {
                if (line === "READY") root.ready = true;
            }
        }
        onExited: {
            root.ready = false;
            restart.start();
        }
    }

    //if the daemon dies (or another copy holds the lock), try again later
    Timer {
        id: restart
        interval: 15000
        onTriggered: daemon.running = true
    }
}