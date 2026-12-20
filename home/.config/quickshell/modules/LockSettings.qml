pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//Lockscreen settings store: one JSON file, read at startup, saved shortly after every change
Singleton {
    id: root

    //--- values
    property string scene: "AsciiField"
    property string transition: "dissolve"         //dissolve | shutter
    property bool use24h: false
    property real asciiGamma: 1.0                  //>1 darker ASCII desktop, <1 brighter
    property string palette: "teal"

    //scene = ASCII scene colour, ghost = the ASCII desktop in the dissolve, beam = the sweeping beam
    readonly property var palettes: ({
        teal: { scene: "#2f6f8f", ghost: "#8da2b8", beam: "#bfe9ff" },
        amber: { scene: "#8f6a2f", ghost: "#b8a28d", beam: "#ffe9bf" },
        green: { scene: "#2f8f5a", ghost: "#8db8a0", beam: "#bfffd9" },
        ice: { scene: "#5a7a9f", ghost: "#a8b8c8", beam: "#e8f4ff" },
        mono: { scene: "#6a6a7a", ghost: "#9a9aad", beam: "#e8e8f0" },
        crimson: { scene: "#8f2f2f", ghost: "#b88d8d", beam: "#ffbfbf" },
        auto: { scene: Theme.lockScene, ghost: Theme.lockGhost, beam: Theme.lockBeam }
    })
    readonly property var colors: palettes[palette] || palettes.teal

    readonly property string path: (Quickshell.env("HOME") || "") + "/.config/quickshell/lock-settings.json"
    readonly property string legacyScenePath: (Quickshell.env("HOME") || "") + "/.config/quickshell/lockscenes/current"

    function dump() {
        return JSON.stringify({
            "scene": scene,
            "transition": transition,
            "use24h": use24h,
            "asciiGamma": asciiGamma,
            "palette": palette
        })
    }

    //Returns true when the change was accepted
    function set(key, value) {
        if (key === "scene" && typeof value === "string" && value.length > 0) {
            scene = value
        } else if (key === "transition" && (value === "dissolve" || value === "shutter")) {
            transition = value
        } else if (key === "use24h") {
            use24h = (value === true || value === "true")
        } else if (key === "asciiGamma") {
            var g = parseFloat(value)
            if (isNaN(g)) return false
            asciiGamma = Math.max(0.3, Math.min(3.0, Math.round(g * 10) / 10))
        } else if (key === "palette" && palettes[value] !== undefined) {
            palette = value
        } else {
            console.log("LockSettings: ignored", key, value)
            return false
        }
        saveTimer.restart()
        return true
    }

    function applyJson(t) {
        try {
            var o = JSON.parse(t)
            if (typeof o.scene === "string" && o.scene.length > 0) scene = o.scene
            if (o.transition === "dissolve" || o.transition === "shutter") transition = o.transition
            if (typeof o.use24h === "boolean") use24h = o.use24h
            if (typeof o.asciiGamma === "number") asciiGamma = Math.max(0.3, Math.min(3.0, o.asciiGamma))
            if (typeof o.palette === "string" && palettes[o.palette] !== undefined) palette = o.palette
        } catch (e) {
            //No (valid) settings file yet: take the scene from the old lockscenes/current file once
            console.log("LockSettings: no settings file yet, migrating")
            legacyProc.running = false
            legacyProc.command = ["cat", root.legacyScenePath]
            legacyProc.running = true
        }
    }

    function writeNow() {
        writeProc.running = false
        writeProc.command = ["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && printf '%s' \"$1\" > \"$2\"", "sh", root.dump(), root.path]
        writeProc.running = true
    }

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.writeNow()
    }

    Process { id: writeProc }

    Process {
        id: readProc
        stdout: StdioCollector {
            onStreamFinished: root.applyJson(text)
        }
    }

    Process {
        id: legacyProc
        stdout: StdioCollector {
            onStreamFinished: {
                var s = text.trim()
                if (s.length > 0) root.scene = s
                root.writeNow()
            }
        }
    }

    Component.onCompleted: {
        readProc.command = ["cat", root.path]
        readProc.running = true
    }
}