pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- OBS STATS SINGLETON -----------------------------------------------------------
//Watches obs-watch.py's live output stream (wraps obsws-python: status query on connect + RecordStateChanged events after, with an active heartbeat to detect OBS going offline since the event thread dies silently otherwise)
//Exposes obsConnected/recording/recordingState/recordingPath - every module binds to these instead of talking to OBS directly
Singleton {
    id: root

    property bool obsConnected: false
    property bool recording: false
    property bool paused: false
    property string recordingState: "STOPPED"      //STOPPED/STARTING/STARTED/STOPPING
    property string recordingPath: ""

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-venv/bin/python", Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-watch.py"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim();

                if (line === "OBS_CONNECTED") {
                    root.obsConnected = true;
                    return;
                }

                if (line.startsWith("OBS_OFFLINE")) {
                    root.obsConnected = false;
                    root.recording = false;
                    root.recordingState = "STOPPED";
                    root.recordingPath = "";
                    return;
                }

                if (line.startsWith("RECSTATE|")) {
                    //Format: "RECSTATE|STATE|PATH", ex: "RECSTATE|STARTED|/home/user/foo.mp4"
                    let parts = line.split("|");
                    if (parts.length === 3) {
                        let state = parts[1];
                        let path = parts[2];

                        root.recordingState = state;
                        //NOTE: PAUSED/RESUMED state string not yet confirmed on this OBS version - will update this condition once verified
                        root.recording = (state === "STARTED" || state === "STARTING" || state === "RESUMED");
                        root.paused = (state === "PAUSED");
                        root.recordingPath = path === "-" ? "" : path;
                    }
                }

                console.log("ObsStats:", root.obsConnected, root.recording, root.recordingState);
            }
        }
    }
}