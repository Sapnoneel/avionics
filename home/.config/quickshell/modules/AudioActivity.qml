pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- AUDIO ACTIVITY ----------------------------------------------------------
//playing = a playback stream is actually playing; visualizing = playing + a short tail, so the visualizer fades out smoothly and then lets go of the audio device (multipoint headphones need that)
Singleton {
    id: root

    property bool playing: false
    property bool visualizing: false
    readonly property int tailMs: 3000

    onPlayingChanged: {
        if (playing) {
            tail.stop()
            visualizing = true
        } else {
            tail.restart()
        }
    }

    Timer {
        id: tail
        interval: root.tailMs
        onTriggered: root.visualizing = false
    }

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/audio-active.sh"]
        running: true
        stdout: SplitParser {
            onRead: data => root.playing = data.trim() === "1"
        }
    }
}