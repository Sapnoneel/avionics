pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

//--- AUDIO APPS -----------------------------------------------------------------------
//Per-app stream list + volume/mute (all logic in scripts/audio-apps.sh)
//While a slider is dragged, or just after a write, refreshes are ignored so the UI doesn't jump or rebuild under the user's hand
Singleton {
    id: root

    property var apps: []             //[{id, app, vol, mute, corked}]
    property bool dragging: false
    property double quietUntil: 0
    property string lastText: ""

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/audio-apps.sh"

    Process {
        id: listProc
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.dragging || Date.now() < root.quietUntil) return
                var t = this.text.trim()
                if (t === root.lastText) return
                root.lastText = t
                try { root.apps = JSON.parse(t) } catch (e) { root.apps = [] }
            }
        }
    }

    function refresh() { listProc.running = true }

    function patch(id, vol, mute) {
        var out = []
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i]
            out.push(a.id === id
                ? { id: a.id, app: a.app, vol: vol < 0 ? a.vol : vol, mute: mute === null ? a.mute : mute, corked: a.corked }
                : a)
        }
        apps = out
        lastText = ""
    }

    //sent while dragging (throttled by the slider); no local update so the UI isn't rebuild mid-drag
    function setVolume(id, pct) {
        pct = Math.max(0, Math.min(100, Math.round(pct)))
        Quickshell.execDetached([script, "volume", String(id), String(pct)])
        quietUntil = Date.now() + 700
    }
    //on release: show the final value locally right away
    function commitVolume(id, pct) { patch(id, Math.max(0, Math.min(100, Math.round(pct))), null) }

    function setMute(id, m) {
        Quickshell.execDetached([script, "mute", String(id), m ? "1" : "0"])
        quietUntil = Date.now() + 700
        patch(id, -1, m)
    }
}