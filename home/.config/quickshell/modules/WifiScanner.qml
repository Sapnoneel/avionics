import QtQuick
import Quickshell
import Quickshell.Io

//--- WIFI SCANNER -------------------------------------------------------
//Polls nmcli for every access point in range (all BSSIDs) and keeps a rolling trace of the live signal
Scope {
    id: sc

    property bool active: false
    property real liveSignal: 0                 //0..1 signal of the connected network, fed by the host
    property var aps: []                        //[{ inuse, ssid, bssid, chan, freq, rate, signal (0..1), sec }]
    property var bySsid: ({})                   //ssid -> [aps]
    property var trace: []                      //last samples of liveSignal, oldest first
    readonly property int traceLen: 90

    //nmcli -t escapes ':' inside fields as '\:' - split on bare colons only
    function splitEsc(line) {
        var out = []
        var cur = ""
        for (var i = 0; i < line.length; i++) {
            var ch = line[i]
            if (ch === "\\" && i + 1 < line.length) {
                cur += line[i + 1]
                i++
            } else if (ch === ":") {
                out.push(cur)
                cur = ""
            } else {
                cur += ch
            }
        }
        out.push(cur)
        return out
    }

    function parse(text) {
        var list = []
        var map = {}
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            if (lines[i].trim() === "") continue
            var f = splitEsc(lines[i])
            if (f.length < 8 ||f[1] === "") continue
            var ap = {
                inuse: f[0] === "*",
                ssid: f[1],
                bssid: f[2],
                chan: parseInt(f[3]),
                freq: parseInt(f[4]),
                rate: f[5],
                signal: parseInt(f[6]) / 100,
                sec: f[7]
            }
            list.push(ap)
            if (!map[ap.ssid]) map[ap.ssid] = []
            map[ap.ssid].push(ap)
        }
        sc.aps = list
        sc.bySsid = map
    }

    onActiveChanged: if (active) trace = []

    Process {
        id: proc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,BSSID,CHAN,FREQ,RATE,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: sc.parse(this.text)
        }
    }

    Timer {
        interval: 3000
        running: sc.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            proc.running = false
            proc.running = true
        }
    }

    Timer {
        interval: 1000
        running: sc.active
        repeat: true
        onTriggered: {
            var t = sc.trace.slice()
            t.push(sc.liveSignal)
            if (t.length > sc.traceLen) t = t.slice(t.length - sc.traceLen)
            sc.trace = t
        }
    }
}