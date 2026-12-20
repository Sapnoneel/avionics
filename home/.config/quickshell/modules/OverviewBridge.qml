pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- OVERVIEW BRIDGE -------------------------------------------------------------------
//State + actions for the workspace overview; all logic lives in scripts/ws-overview.sh
Singleton {
    id: root

    property bool started: false
    property bool panelVisible: false
    property var windows: []              //[{address, class, title, ws}]
    property bool dragging: false         //ignore list refreshes while a card is being dragged
    property double quietUntil: 0         //...and briefly after a move, so a stale list can't undo the optimistic update
    property var pendingArgs: []

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/ws-overview.sh"

    Process {
        id: listProc
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.dragging || Date.now() < root.quietUntil) return
                try { root.windows = JSON.parse(this.text) } catch (e) { /* keep the previous list */ root.windows = [] }
            }
        }
    }

    Timer { id: refreshTimer; interval: 900; onTriggered: root.refresh() }

    //focus/goto run after the panel has released keyboard focus, otherwise the compositor may keep focus on the panel
    Timer { id: laterTimer; interval: 160; onTriggered: Quickshell.execDetached(root.pendingArgs) }
    function later(args) { pendingArgs = args; laterTimer.restart() }

    function refresh() { listProc.running = true }
    function open() { refresh(); panelVisible = true }
    function close() { panelVisible = false }
    function toggle() { if (panelVisible) close(); else open() }

    function gotoWorkspace(ws) { close(); later([script, "goto", String(ws)]) }
    function focusWindow(address) { close(); later([script, "focus", address]) }

    function moveWindow(address, ws) {
        var out = []
        for (var i = 0; i < windows.length; i++) {
            var w = windows[i]
            out.push(w.address === address ? { address: w.address, class: w.class, title: w.title, ws: ws } : w)
        }
        windows = out
        quietUntil = Date.now() + 700
        Quickshell.execDetached([script, "move", address, String(ws)])
        refreshTimer.restart()
    }
}