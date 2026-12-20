pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- CHEATSHEET BRIDGE ---------------------------------------------------
//Shared state for the keybind cheat sheet; keybinds.py parses hyprland.lua and merges keybind-labels.json
Singleton {
    id: root

    property bool started: false
    property bool panelVisible: false
    property var groups: []             //[{name, items:[{keys:[...], label, auto}]}]
    property string error: ""

    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/quickshell/scripts"

    Process {
        id: loadProc
        command: [root.scriptsDir + "/keybinds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.groups = JSON.parse(this.text).groups
                    root.error = ""
                } catch (e) {
                    root.groups = []
                    root.error = "keybinds.py failed - run it in a terminal"
                }
            }
        }
    }

    function refresh() { loadProc.running = true }
    function open() { refresh(); panelVisible = true }
    function close() { panelVisible = false }
    function toggle() { if (panelVisible) close(); else open() }
}