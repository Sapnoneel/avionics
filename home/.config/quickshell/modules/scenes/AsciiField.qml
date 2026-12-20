import QtQuick

//Procedural ASCII scene: slow interference field drawn as a character ramp, darkened around the clock (upper centre) and the password field (lower centre)
Item {
    id: scene

    property bool active: true
    property color accent: "#2f6f8f"
    property real t: 0
    property string frameText: ""

    readonly property real cw: Math.max(1, tm.advanceWidth)
    readonly property real ch: Math.max(1, tm.height)
    readonly property int cols: Math.ceil(width / cw)
    readonly property int rows: Math.ceil(height / ch)
    readonly property string ramp: " .:-=+*#%@"

    clip: true

    TextMetrics {
        id: tm
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 18
        text: "M"
    }

    function frame() {
        var out = []
        var L = ramp.length
        var c1x = cols / 2, c1y = rows * 0.40, r1x = cols * 0.30, r1y = rows * 0.26
        var c2x = cols / 2, c2y = rows * 0.80, r2x = cols * 0.22, r2y = rows * 0.12
        for (var y = 0; y < rows; y++) {
            var line = ""
            for (var x = 0; x < cols; x++) {
                var u = x * 0.05
                var v = y * 0.10
                var n = Math.sin(u * 1.3 + t * 0.6) + Math.sin(v * 1.7 - t * 0.45) + Math.sin((u + v) * 0.9 + t * 0.3) + Math.sin(Math.sqrt( u * u + v * v) * 1.4 - t * 0.7)
                n = (n + 4) / 8
                var d1x = (x - c1x) / r1x, d1y = (y - c1y) / r1y
                var d2x = (x - c2x) / r2x, d2y = (y - c2y) / r2y
                var m = Math.min(1, Math.sqrt(d1x * d1x + d1y * d1y), Math.sqrt(d2x * d2x + d2y * d2y))
                n = n * (0.10 + 0.90 * m * m)
                line += ramp[Math.min(L - 1, Math.floor(n * L))]
            }
            out.push(line)
        }
        return out.join("\n")
    }

    Component.onCompleted: frameText = frame()

    Timer {
        interval: 80
        repeat: true
        running: scene.active
        onTriggered: {
            scene.t += 0.08
            scene.frameText = scene.frame()
        }
    }

    Text {
        text: scene.frameText
        color: scene.accent
        opacity: 0.7
        font.family: tm.font.family
        font.pixelSize: 18
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        lineHeightMode: Text.FixedHeight
        lineHeight: scene.ch
    }
}