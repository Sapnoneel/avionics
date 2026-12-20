pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- WALLPAPER STATE ----------------------------------------------------------------------
//Library scan + current selection, persisted in ~/.config/rice/wallpaper.json
//Singletons are lazy: WallpaperController calls init() at launch
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string statePath: home + "/.config/rice/wallpaper.json"

    property string folder: home + "/Pictures/wallpapers"
    property string current: ""
    property var files: []
    property bool loaded: false
    property var meta: ({})                    //path -> [width, height]
    property var previews: ({})                 //path -> palette preview from `wall-palette.py json`
    property var previewQueue: []
    property string previewCur: ""
    property bool previewBusy: false
    readonly property int index: files.indexOf(current)
    readonly property string paletteTool: home + "/.config/quickshell/scripts/wall-palette.py"
    property bool applyDirty: false
    property var applyAccent: -1              //-1 = uses the saved choice; a number = candidate index; "#rrggbb" = custom
    property string lastApply: ""
    property string transition: "fade"        //fade | radar | iris | raster | glitch | sketch | summon | constellation | decode | random
    property var posters: ({})                //video path -> poster image
    property bool livePaused: false           //manual pause of live wallpapers
    property bool pauseOnBattery: true        //pause live wallpapers while on battery
    property bool pauseOnFullscreen: true     //pause live wallpapers while a fullscreen window is focused
    property string liveStatus: "NO LIVE WALLPAPER"
    property int autoMin: 0                   //auto-rotate interval in minutes, 0 = off
    property bool autoRandom: false
    property bool schedOn: false
    property string dayWall: ""
    property string nightWall: ""
    property int dayStart: 420                //minutes after midnight (07:00)
    property int nightStart: 1140             //19:00
    property string schedPeriod: ""
    readonly property var transitions: ["fade", "radar", "iris", "raster", "glitch", "sketch", "summon", "constellation", "decode", "random"]

    function init() {
        readProc.running = false
        readProc.command = ["cat", root.statePath]
        readProc.running = true
    }

    function nameOf(p) { return p.substring(p.lastIndexOf("/") + 1) }

    function isVideo(p) { return /\.(mp4|webm|mkv|mov)$/i.test(p) }
    function stillOf(p) {
        if (posters[p] !== undefined) return posters[p]
        return isVideo(p) ? "" : p
    }

    //accepts a full path or just the file name
    function resolve(p) {
        if (files.indexOf(p) >= 0) return p
        for (var i = 0; i < files.length; i++) if (nameOf(files[i]) === p) return files[i]
        return ""
    }

    function set(p, accent) {
        var r = resolve(p)
        if ( r === "") {
            console.log("WallpaperState: not in library:", p)
            return false
        }
        current = r
        applyTheme(accent)
        saveTimer.restart()
        return true
    }

    function step(d) {
        if (files.length === 0) return
        var i = index < 0 ? 0 : (index + d + files.length) % files.length
        set(files[i])
    }

    function random() {
        if (files.length < 2) return
        var i
        do { i = Math.floor(Math.random() * files.length) } while (i === index)
        set(files[i])
    }

    function refresh() {
        listProc.running = false
        listProc.command = ["sh", "-c", "find \"$1\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \\) | sort", "sh", root.folder]
        listProc.running = true
    }

    function previewKey(p, idx) { return idx === undefined ? p : p + "|" + idx }

    function wantPreview(p, front, idx) {
        var key = previewKey(p, idx)
        if (p === "" || previews[key] !== undefined || previewCur === key) return
        var q = previewQueue.filter(function(x) { return x.key !== key })
        var item = { key: key, path: p, idx: idx }
        if (front) q.unshift(item)
        else q.push(item)
        previewQueue = q
        pumpPreview()
    }

    function pumpPreview() {
        if (previewBusy || previewQueue.length === 0) return
        var q = previewQueue.slice()
        var it = q.shift()
        previewQueue = q
        previewCur = it.key
        previewBusy = true
        var cmd = [paletteTool, "json", it.path]
        if (it.idx !== undefined) cmd.push(String(it.idx))
        previewProc.command = cmd
        previewProc.running = false
        previewProc.running = true
    }

    function dropPreview(p) {
        var pv = Object.assign({}, previews)
        delete pv[p]
        previews = pv
    }

    function applyTheme(accent) {
        applyAccent = (accent === undefined) ? -1 : accent
        if (applyProc.running) {          //a run is in flight: run once more when it ends
            applyDirty = true
            return
        }
        startApply()
    }

    function startApply() {
        applyDirty = false
        var cmd = [paletteTool, "apply", current]
        if (applyAccent !== -1 && String(applyAccent) !== "NaN") cmd.push(String(applyAccent))
        applyProc.command = cmd
        applyProc.running = true
    }

    function dump() {
        return JSON.stringify({
            "folder": folder, "current": current, "transition": transition,
            "livePaused": livePaused, "pauseOnBattery": pauseOnBattery, "pauseOnFullscreen": pauseOnFullscreen,
            "autoMin": autoMin, "autoRandom": autoRandom,
            "schedOn": schedOn, "dayWall": dayWall, "nightWall": nightWall, "dayStart": dayStart, "nightStart": nightStart
        })
    }

    function applyJson(t) {
        try {
            var o = JSON.parse(t)
            if (typeof o.folder === "string" && o.folder.length > 0) folder = o.folder
            if (typeof o.current === "string") current = o.current
            if (typeof o.transition === "string" && transitions.indexOf(o.transition) >= 0) transition = o.transition
            if (typeof o.livePaused === "boolean") livePaused = o.livePaused
            if (typeof o.pauseOnBattery === "boolean") pauseOnBattery = o.pauseOnBattery
            if (typeof o.pauseOnFullscreen === "boolean") pauseOnFullscreen = o.pauseOnFullscreen
            if (typeof o.autoMin === "number") autoMin = o.autoMin
            if (typeof o.autoRandom === "boolean") autoRandom = o.autoRandom
            if (typeof o.schedOn === "boolean") schedOn = o.schedOn
            if (typeof o.dayWall === "string") dayWall = o.dayWall
            if (typeof o.nightWall === "string") nightWall = o.nightWall
            if (typeof o.dayStart === "number") dayStart = o.dayStart
            if (typeof o.nightStart === "number") nightStart = o.nightStart
        } catch (e) {
            console.log("WallpaperState: no state file yet")
        }
        refresh()
    }

    function writeNow() {
        writeProc.running = false
        writeProc.command = ["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && printf '%s' \"$1\" > \"$2\"", "sh", root.dump(), root.statePath]
        writeProc.running = true
    }

    function setTransition(name) {
        if (transitions.indexOf(name) < 0) return false
        transition = name
        saveTimer.restart()
        return true
    }

    function setLivePaused(v) {
        livePaused = v
        saveTimer.restart()
    }

    function setPauseOnBattery(v) {
        pauseOnBattery = v
        saveTimer.restart()
    }

    function setPauseOnFullscreen(v) {
        pauseOnFullscreen = v
        saveTimer.restart()
    }

    function setFolder(p) {
        if (p === "" || p === folder) return
        folder = p
        saveTimer.restart()
        refresh()
    }

    function setAutoMin(v) {
        autoMin = v
        saveTimer.restart()
    }

    function setAutoRandom(v) {
        autoRandom = v
        saveTimer.restart()
    }

    function setSchedOn(v) {
        schedOn = v
        schedPeriod = ""
        saveTimer.restart()
        checkSchedule()
    }

    function setDayWall(p) {
        dayWall = p
        saveTimer.restart()
    }

    function setNightWall(p) {
        nightWall = p
        saveTimer.restart()
    }

    function setDayStart(m) {
        dayStart = m
        schedPeriod = ""
        saveTimer.restart()
        checkSchedule()
    }

    function setNightStart(m) {
        nightStart = m
        schedPeriod = ""
        saveTimer.restart()
        checkSchedule()
    }

    function periodNow() {
        var d = new Date()
        var m = d.getHours() * 60 + d.getMinutes()
        var day = dayStart < nightStart ? (m >= dayStart && m < nightStart) : (m >= dayStart || m < nightStart)
        return day ? "day" : "night"
    }

    function checkSchedule() {
        if (!schedOn || files.length === 0) return
        var p = periodNow()
        if (p === schedPeriod) return
        schedPeriod = p
        var w = p === "day" ? dayWall : nightWall
        if (w !== "" && w !== current) set(w)
    }

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.writeNow()
    }

    Timer {
        id: pumpTimer
        interval: 40
        onTriggered: root.pumpPreview()
    }

    Timer {
        id: rotateTimer
        interval: Math.max(1, root.autoMin) * 60000
        running: root.autoMin > 0 && root.files.length > 1 && !root.schedOn
        repeat: true
        onTriggered: {
            if (root.autoRandom) root.random()
            else root.step(1)
        }
    }

    Timer {
        interval: 60000
        running: root.schedOn
        repeat: true
        onTriggered: root.checkSchedule()
    }

    Process { id: writeProc }

    Process {
        id: readProc
        stdout: StdioCollector {
            onStreamFinished: root.applyJson(text)
        }
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) if (lines[i].length > 0) out.push(lines[i])
                root.files = out
                if (out.length > 0) {
                    metaProc.command = [root.paletteTool, "meta"].concat(out)
                    metaProc.running = false
                    metaProc.running = true
                }
                var vids = out.filter(function(f) { return root.isVideo(f) })
                if (vids.length > 0) {
                    posterProc.command = [root.paletteTool, "poster"].concat(vids)
                    posterProc.running = false
                    posterProc.running = true
                }
                if (out.length > 0 && out.indexOf(root.current) < 0) {
                    root.current = out[0]
                    saveTimer.restart()
                }
                root.loaded = true
                root.checkSchedule()
            }
        }
    }

    Process {
        id: applyProc
        stdout: StdioCollector {
            onStreamFinished: if (text.length > 0) root.lastApply = text.trim()
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) console.log("wall-palette said:", text.trim())
        }
        onExited: {
            root.dropPreview(root.current)
            if (root.applyDirty) root.startApply()
        }
    }

    Process {
        id: previewProc
        stdout: StdioCollector {
            onStreamFinished: {
                var p = root.previewCur
                try {
                    var o = JSON.parse(text)
                    var pv = Object.assign({}, root.previews)
                    pv[p] = o
                    root.previews = pv
                } catch (e) {
                    console.log("WallpaperState: preview failed for", p)
                }
                root.previewBusy = false
                root.previewCur = ""
                pumpTimer.restart()
            }
        }
    }

    Process {
        id: metaProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.meta = JSON.parse(text)
                } catch (e) {
                    console.log("WallpaperState: meta failed")
                }
            }
        }
    }

    Process {
        id: posterProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.posters = JSON.parse(text)
                } catch (e) {
                    console.log("WallpaperState: poster failed")
                }
            }
        }
    }
}