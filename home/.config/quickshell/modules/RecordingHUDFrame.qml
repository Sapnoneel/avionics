import QtQuick

Item {
    id: frame
    property color lineColor: Theme.ink
    property real lineOpacity: 0.85

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            var gap = w * 0.07
            var chamfer = Math.min(w, h) * 0.10
            var pad = 6

            var halfw = w / 2
            var x0L = pad, x1L = halfw - gap / 2
            var x0R = halfw + gap / 2, x1R = w - pad
            var y0 = pad, y1 = h - pad

            ctx.strokeStyle = frame.lineColor
            ctx.globalAlpha = frame.lineOpacity
            ctx.lineWidth = 1.2
            ctx.lineCap = "round"

            function drawBracket(xInner, xOuter, mirrored) {
                ctx.beginPath()
                ctx.moveTo(xInner, y0)
                ctx.lineTo(xOuter + (mirrored ? chamfer : -chamfer), y0)
                ctx.lineTo(xOuter, y0 + chamfer)
                ctx.lineTo(xOuter, y1 - chamfer)
                ctx.lineTo(xOuter + (mirrored ? chamfer : -chamfer), y1)
                ctx.lineTo(xInner, y1)
                ctx.stroke()

                //Small tick marks along the outer vertical edge
                var tickCount = 4
                var tickLen = 6
                for (var i = 0; i < tickCount; i++) {
                    var ty = y0 + chamfer + (i + 0.5) * ((y1 - chamfer - (y0 + chamfer)) / tickCount)
                    ctx.beginPath()
                    ctx.moveTo(xOuter + (mirrored ? 2 : -2), ty)
                    ctx.lineTo(xOuter + (mirrored ? 2 + tickLen : -2 - tickLen), ty)
                    ctx.stroke()
                }
            }

            drawBracket(x1L, x0L, false)
            drawBracket(x0R, x1R, true)

            //Small cross-mark accents, top-center and bottom-center of the gap
            function cross(cx, cy) {
                var s = 3
                ctx.beginPath()
                ctx.moveTo(cx - s, cy); ctx.lineTo(cx + s, cy)
                ctx.moveTo(cx, cy - s); ctx.lineTo(cx, cy + s)
                ctx.stroke()
            }
            cross(halfw, y0 + 4)
            cross(halfw, y1 - 4)

            ctx.globalAlpha = 1.0
        }
    }

    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
}