pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- AUDIO SINKS --------------------------------------------------------------------
//Output device list + switching (all logic in scripts/audio-sinks.sh); `switched` tells the visualizer to re-attach to the new default sink
Singleton {
    id: root

    property var sinks: []                //[{name, desc, state, def, kind}]
    property bool pendingSwitch: false
    signal switched()

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/audio-sinks.sh"

    Process {
        id: listProc
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.sinks = JSON.parse(this.text) } catch (e) { root.sinks = [] }
            }
        }
    }

    Timer {
        id: after
        interval: 300
        onTriggered: {
            root.refresh()
            if (root.pendingSwitch) {
                root.pendingSwitch = false
                root.switched()
            }
        }
    }

    function refresh() { listProc.running = true }

    function select(name) {
        Quickshell.execDetached([script, "set", name])
        pendingSwitch = true
        after.restart()
    }
}