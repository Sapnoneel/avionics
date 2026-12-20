import QtQuick

//Lock-in transition: the pre-lock screenshot becomes ASCII glyphs, then a scan beam sweeps left to right and dissolves the glyphs into the live scene underneath
Item {
    id: dz

    property string source: ""              //screenshot image url
    property string asciiText: ""           //rows joined by \n (from `ascii-forge shot`)
    property int cols: 160
    property int rows: 41
    property int band: 14                   //beam width in cells
    property int sweepMs: 1000
    property int fadeMs: 320
    property int waitMs: 800                //give up waiting for the ASCII after this long

    property color ghostColor: "#8da2b8"
    property color beamColor: "#bfe9ff"

    property bool done: false
    property bool started: false
    property bool waiting: false
    property bool revealedSent: false
    property bool restoreDesktop: true     //false = end on the dark glyph screen instead of the screenshot
    property real beam: -100
    property real shotOpacity: 1
    property var grid: []
    property string baseText: ""
    property string beamText: ""
    readonly property string glyphs: "01#%&@$▓▒░"

    signal revealed()
    signal finished()

    TextMetrics {
        id: tm
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 100
        text: "M"
    }
    readonly property real advRatio: Math.max(0.1, tm.advanceWidth / 100)
    readonly property int px: Math.max(4, Math.floor(width / (Math.max(1, cols) * advRatio)))
    readonly property real gridW: cols * px * advRatio
    readonly property real cw: width / Math.max(1, cols)

    visible: source !== "" && !done

    function play() {
        seq.stop()
        fallback.stop()
        waitTimer.stop()
        done = false
        started = false
        revealedSent = false
        beam = -band
        shotOpacity = 1
        baseText = ""
        beamText = ""
        waiting = true
        waitTimer.restart()
        tryStart()
    }

    //Unlock: beam sweeps right to left turning everything into the ASCII desktop, then the screenshot fades in
    function playReverse() {
        seq.stop()
        fallback.stop()
        waitTimer.stop()
        seqRev.stop()
        if (asciiText === "") { finished(); return }
        grid = asciiText.split("\n")
        rows = grid.length
        cols = grid[0].length
        done = false
        waiting = false
        revealedSent = true
        shotOpacity = 0
        beam = cols + band
        started = true
        rebuild()
        seqRev.restart()
    }

    function tryStart() {
        if (!waiting || asciiText === "") return
        grid = asciiText.split("\n")
        rows = grid.length
        cols = grid[0].length
        beam = -band
        rebuild()
        waiting = false
        started = true
        waitTimer.stop()
        seq.restart()
    }

    function sendRevealed() {
        if (revealedSent) return
        revealedSent = true
        revealed()
    }

    function rebuild() {
        var G = glyphs
        var b0 = beam - band
        var base = []
        var bm = []
        for (var y = 0; y < grid.length; y++) {
            var row = grid[y]
            var rb = ""
            var rm = ""
            for (var x = 0; x < cols; x++) {
                var u = row.charAt(x)
                if (u === "") u = " "
                if (x < b0) {
                    rb += " "
                    rm += " "
                } else if (x < beam) {
                    rb += " "
                    if ( u === " ") rm += (Math.random() < 0.08 ? G.charAt(Math.floor(Math.random() * G.length)) : " ")
                    else rm += G.charAt(Math.floor(Math.random() * G.length))
                } else {
                    rb += u
                    rm += " "
                }
            }
            base.push(rb)
            bm.push(rm)
        }
        baseText = base.join("\n")
        beamText = bm.join("\n")
    }

    onAsciiTextChanged: tryStart()
    onBeamChanged: if (started && beam > cols * 0.35) sendRevealed()

    //Screenshot fades into the glyphs version, then beam sweeps across
    SequentialAnimation {
        id: seq
        NumberAnimation { target: dz; property: "shotOpacity"; to: 0; duration: dz.fadeMs; easing.type: Easing.OutQuad }
        NumberAnimation { target: dz; property: "beam"; from: -dz.band; to: dz.cols + dz.band; duration: dz.sweepMs; easing.type: Easing.InOutSine }
        ScriptAction { script: dz.done = true }
    }

    SequentialAnimation {
        id: seqRev
        NumberAnimation { target: dz; property: "beam"; from: dz.cols + dz.band; to: -dz.band; duration: 800; easing.type: Easing.InOutSine }
        NumberAnimation { target: dz; property: "shotOpacity"; to: dz.restoreDesktop ? 1 : 0; duration: 300 }
        ScriptAction { script: dz.finished() }
    }

    //ASCII not ready in time: just fade the screenshot out
    Timer {
        id: waitTimer
        interval: dz.waitMs
        onTriggered: {
            if (!dz.waiting) return
            dz.waiting = false
            dz.sendRevealed()
            fallback.restart()
        }
    }
    SequentialAnimation {
        id: fallback
        NumberAnimation { target: dz; property: "shotOpacity"; to: 0; duration: 300 }
        ScriptAction { script: dz.done = true }
    }

    Timer {
        interval: 33
        repeat: true
        running: dz.started && !dz.done
        onTriggered: dz.rebuild()
    }

    //Dark backdrop in columns; each column fades out as the beam passes it
    Repeater {
        model: dz.cols
        Rectangle {
            x: index * dz.cw
            width: dz.cw + 1
            height: dz.height
            color: "#0a0a0a"
            opacity: Math.max(0, Math.min(1, (index - (dz.beam - dz.band)) / dz.band))
            visible: opacity > 0.002
        }
    }

    //Glyphs ahead of the beam (the desktop as ASCII)
    Text {
        x: (dz.width - dz.gridW) / 2
        text: dz.baseText
        color: dz.ghostColor
        opacity: 0.9
        font.family: tm.font.family
        font.pixelSize: dz.px
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        lineHeightMode: Text.FixedHeight
        lineHeight: dz.rows > 0 ? dz.height / dz.rows : 1
    }

    //Glyphs inside the beam band (scrambling)
    Text {
        x: (dz.width - dz.gridW) / 2
        text: dz.beamText
        color: dz.beamColor
        font.family: tm.font.family
        font.pixelSize: dz.px
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        lineHeightMode: Text.FixedHeight
        lineHeight: dz.rows > 0 ? dz.height / dz.rows : 1
    }

    //The real screenshot on top, fading away
    Image {
        anchors.fill: parent
        source: dz.source
        opacity: dz.shotOpacity
        fillMode: Image.Stretch
        asynchronous: false
        cache: true
    }
}