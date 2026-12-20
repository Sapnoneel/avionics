import QtQuick
import Quickshell.Io

//Plays a pre-rendered ASCII animation made by ascii-forge
//(.asc file: header line "ASCV1 cols rows fps frames", then frames separated by form feeds)
Item {
    id: scene

    property bool active: true
    property color accent: "#2f6f8f"
    property string file: ""

    property var frames: []
    property int cols: 0
    property int rows: 0
    property int fps: 12
    property int idx: 0
    property string current: ""

    clip: true

    TextMetrics {
        id: tm
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 100
        text: "M"
    }
    readonly property real advRatio: Math.max(0.1, tm.advanceWidth / 100)

    function load() {
        if (scene.file === "") return
        reader.running = false
        reader.command = ["cat", scene.file]
        reader.running = true
    }

    onFileChanged: load()
    Component.onCompleted: load()

    Process {
        id: reader

        stdout: StdioCollector {
            onStreamFinished: {
                var nl = text.indexOf("\n")
                if (nl < 0) { console.log("AsciiPlayer: empty output for:", scene.file); return }
                var h = text.slice(0, nl).split(" ")
                if (h[0] !== "ASCV1" || h.length < 5) { console.log("AsciiPlayer: bad header:", text.slice(0, nl)); return }
                scene.cols = parseInt(h[1])
                scene.rows = parseInt(h[2])
                scene.fps = Math.max(1, parseInt(h[3]))
                scene.frames = text.slice(nl + 1).split("\f")
                scene.idx = 0
                scene.current = scene.frames[0]
                console.log("AsciiPlayer: loaded", scene.frames.length, "frames,", scene.cols + "x" + scene.rows, "@", scene.fps, "fps")
            }
        }

        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) console.log("AsciiPlayer: cat said:", text.trim())
        }
    }

    Timer {
        interval: 1000 / scene.fps
        repeat: true
        running: scene.active && scene.frames.length > 1
        onTriggered: {
            scene.idx = (scene.idx + 1) % scene.frames.length
            scene.current = scene.frames[scene.idx]
        }
    }

    Text {
        x: (scene.width - paintedWidth) / 2
        text: scene.current
        color: scene.accent
        opacity: 0.7
        font.family: tm.font.family
        font.pixelSize: Math.max(4, Math.floor(scene.width / (Math.max(1, scene.cols) * scene.advRatio)))
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        lineHeightMode: Text.FixedHeight
        lineHeight: scene.rows > 0 ? scene.height / scene.rows : 1
    }
}