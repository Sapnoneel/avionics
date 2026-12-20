import QtQuick

Item {
    id: frame
    property color baseColor: Theme.hudDeep
    property color accentColor: Theme.hud
    property color glowColor: Theme.hudHot
    property int notchSize: 6
    property int notchCount: 4

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height, n = frame.notchSize

            ctx.fillStyle = frame.baseColor
            ctx.beginPath()
            ctx.moveTo(0, 0)

            //top edge with notches
            var seg = w / (frame.notchCount * 2 + 1)
            for (var i = 0; i <= frame.notchCount * 2; i++) {
                var x = i * seg
                if (i % 2 === 1) {
                    ctx.lineTo(x, 0)
                    ctx.lineTo(x, n)
                    ctx.lineTo(x + seg, n)
                    ctx.lineTo(x + seg, 0)
                } else {
                    ctx.lineTo(x, 0)
                }
            }
            ctx.lineTo(w, 0)
            ctx.lineTo(w, h)

            //bottom edge with notches (mirrored)
            for ( var j = frame.notchCount * 2; j >= 0; j--) {
                var x2 = j * seg
                if (j % 2 === 1) {
                    ctx.lineTo(x2 + seg, h)
                    ctx.lineTo(x2 + seg, h - n)
                    ctx.lineTo(x2, h - n)
                    ctx.lineTo(x2, h)
                } else {
                    ctx.lineTo(x2, h)
                }
            }
            ctx.lineTo(0, h)
            ctx.closePath()
            ctx.fill()
            ctx.strokeStyle = frame.accentColor
            ctx.lineWidth = 1
            ctx.stroke()

            //corner crosshair brackets
            var bl = 10                 //bracket arm length
            ctx.strokeStyle = frame.glowColor
            ctx.lineWidth = 1.5

            //top-left
            ctx.beginPath()
            ctx.moveTo(0, bl); ctx.lineTo(0, 0); ctx.lineTo(bl, 0)
            ctx.stroke()

            //top-left
            ctx.beginPath()
            ctx.moveTo(w - bl, 0); ctx.lineTo(w, 0); ctx.lineTo(w, bl)
            ctx.stroke()

            //bottom-left
            ctx.beginPath()
            ctx.moveTo(0, h - bl); ctx.lineTo(0, h); ctx.lineTo(bl, h)
            ctx.stroke()

            //bottom-right
            ctx.beginPath()
            ctx.moveTo(w - bl, h); ctx.lineTo(w, h); ctx.lineTo(w, h - bl)
            ctx.stroke()
        }
    }

    onBaseColorChanged: canvas.requestPaint()
    onAccentColorChanged: canvas.requestPaint()
    onGlowColorChanged: canvas.requestPaint()
}