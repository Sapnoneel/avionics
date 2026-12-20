pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- CLIPBOARD BRIDGE --------------------------------------------------------------
//Shared state + actions for the clipboard manager; all heavy logic lives in the clip-*.sh scripts
Singleton {
    id: root

    //--- STATE ---------------------------------
    property bool started: false
    property bool panelVisible: false
    property var history: []             //[{id, type, preview, thumb}] newest first
    property var pins: []                //[{name, type, preview, thumb, pinned}] newest first
    property bool privateMode: false
    property int privateLeft: 0          //seconds of private mode remaining (0 when recording)
    property string targetClass: ""      //window class focused when the panel was opened (decides Ctrl+V vs Ctrl+Shift+V)
    property int posX: -1                //saved panel position (-1 = default bottom-center)
    property int posY: -1

    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/quickshell/scripts"

    //--- WATCHER (wl-paste text + image -> cliphist) --------------------------------------------
    Process {
        id: watcher
        command: [root.scriptsDir + "/clip-watch.sh"]
        running: root.started
        onExited: restartTimer.restart()
    }
    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: if (root.started) watcher.running = true
    }

    //--- DATA LOADERS ------------------------------------------------------------
    Process {
        id: listProc
        command: [root.scriptsDir + "/clip-list.sh", "60"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.history = JSON.parse(this.text) } catch (e) { root.history = [] }
            }
        }
    }
    Process {
        id: pinsProc
        command: [root.scriptsDir + "/clip-pins.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.pins = JSON.parse(this.text) } catch (e) { root.pins = [] }
            }
        }
    }
    Process {
        id: privProc
        command: [root.scriptsDir + "/clip-private.sh", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = this.text.trim()
                root.privateMode = (t.indexOf("private") === 0)
                var p = t.split(" ")
                root.privateLeft = (p.length > 1) ? (parseInt(p[1]) || 0) : 0
            }
        }
    }

    //--- OPEN: capture the focused window FIRST, then show --------------------------------------
    Process {
        id: activeProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.targetClass = JSON.parse(this.text).class || "" } catch (e) { root.targetClass = "" }
                root.refresh()
                root.panelVisible = true
            }
        }
    }

    //--- SAVED PANEL POSITION -------------------------------------------
    Process {
        id: posProc
        command: [root.scriptsDir + "/clip-pos.sh", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = this.text.trim().split(" ")
                if (p.length === 2 && !isNaN(parseInt(p[0])) && !isNaN(parseInt(p[1]))) {
                    root.posX = parseInt(p[0])
                    root.posY = parseInt(p[1])
                }
            }
        }
    }
    onStartedChanged: if (started) posProc.running = true

    function savePos(x, y) {
        posX = x
        posY = y
        Quickshell.execDetached([scriptsDir + "/clip-pos.sh", "set", String(x), String(y)])
    }

    //--- ONE-SHOT ACTIONS ------------------------------------------------
    //each action runs detached so rapid actions never kill each other; lists refresh shortly after
    Timer {
        id: refreshTimer
        interval: 400
        onTriggered: root.refresh()
    }
    function runAction(args) {
        Quickshell.execDetached(args)
        refreshTimer.restart()
    }

    //--- PUBLIC API -------------------------------------------------------
    function refresh() {
        listProc.running = true
        pinsProc.running = true
        privProc.running = true
    }
    function open () { if (!panelVisible) activeProc.running = true }
    function close () { panelVisible = false }
    function toggle () { if (panelVisible) close(); else open() }

    //ref = numeric history id or a pin file name
    function copyEntry(ref) { runAction([scriptsDir + "/clip-copy.sh", String(ref)]) }
    function deleteEntry(id) { runAction([scriptsDir + "/clip-delete.sh", String(id)]) }
    function pinEntry(id) { runAction([scriptsDir + "/clip-pin.sh", String(id)]) }
    function unpinEntry(name) { runAction([scriptsDir + "/clip-unpin.sh", String(name)]) }
    function togglePrivate() { runAction([scriptsDir + "/clip-private.sh", "toggle"]) }
    function wipeHistory() { runAction([scriptsDir + "/clip-wipe.sh"]) }

    //copy + send the paste shortcut to the window that was focused when the panel opened
    function pasteEntry(ref) {
        Quickshell.execDetached([scriptsDir + "/clip-paste.sh", String(ref), targetClass])
        close()
    }
}