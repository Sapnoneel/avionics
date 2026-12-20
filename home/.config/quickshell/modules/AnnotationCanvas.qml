import QtQuick

Canvas {
    id: cv

    property real fitScale: 1
    property var items: []
    property var current: null

    onItemsChanged: requestPaint()
    onCurrentChanged: requestPaint()
    onFitScaleChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function drawStroke(ctx, s) {
        var p = s.points
        if (!p || p.length === 0) return
        ctx.save()
        ctx.globalAlpha = s.alpha
        ctx.strokeStyle = s.color
        ctx.lineWidth = s.width
        ctx.lineCap = s.cap
        ctx.lineJoin = "round"
        ctx.beginPath()
        ctx.moveTo(p[0].x, p[0].y)
        if (p.length === 1) {
            ctx.lineTo(p[0].x + 0.01, p[0].y)
        } else if (p.length === 2) {
            ctx.lineTo(p[1].x, p[1].y)
        } else {
            for (var i = 1; i < p.length - 1; i++) {
                var mx = (p[i].x + p[i + 1].x) / 2
                var my = (p[i].y + p[i + 1].y) / 2
                ctx.quadraticCurveTo(p[i].x, p[i].y, mx, my)
            }
            ctx.lineTo(p[p.length - 1].x, p[p.length - 1].y)
        }
        ctx.stroke()
        ctx.restore()
    }

    function drawShape(ctx, s) {
        var x1 = s.x1, y1 = s.y1, x2 = s.x2, y2 = s.y2
        ctx.save()
        ctx.strokeStyle = s.color
        ctx.fillStyle = s.color
        ctx.lineWidth = s.width
        ctx.lineCap = "round"
        ctx.lineJoin = (s.kind === "rect") ? "miter" : "round"
        ctx.beginPath()

        if (s.kind === "rect") {
            ctx.rect(Math.min(x1, x2), Math.min(y1, y2), Math.abs(x2 - x1), Math.abs(y2 - y1))
            ctx.stroke()
        } else if (s.kind === "ellipse") {
            var cx = (x1 + x2) / 2, cy = (y1 + y2) / 2
            var rx = Math.abs(x2 - x1) / 2, ry = Math.abs(y2 - y1) / 2
            var k = 0.5522847498
            ctx.moveTo(cx + rx, cy)
            ctx.bezierCurveTo(cx + rx, cy + k * ry, cx + k * rx, cy + ry, cx, cy + ry)
            ctx.bezierCurveTo(cx - k * rx, cy + ry, cx - rx, cy + k * ry, cx - rx, cy)
            ctx.bezierCurveTo(cx - rx, cy - k * ry, cx - k * rx, cy - ry, cx, cy - ry)
            ctx.bezierCurveTo(cx + k * rx, cy - ry, cx + rx, cy - k * ry, cx + rx, cy)
            ctx.closePath()
            ctx.stroke()
        } else if (s.kind === "line") {
            ctx.moveTo(x1, y1)
            ctx.lineTo(x2, y2)
            ctx.stroke()
        } else if (s.kind === "arrow") {
            var ang = Math.atan2(y2 - y1, x2 - x1)
            var head = Math.max(14, s.width * 4)
            var spread = 0.5
            //shaft stops inside the head so the tip stays sharp
            var sx = x2 - Math.cos(ang) * head * 0.7
            var sy = y2 - Math.sin(ang) * head * 0.7
            ctx.moveTo(x1, y1)
            ctx.lineTo(sx, sy)
            ctx.stroke()

            ctx.beginPath()
            ctx.moveTo(x2, y2)
            ctx.lineTo(x2 - head * Math.cos(ang - spread), y2 - head * Math.sin(ang - spread))
            ctx.lineTo(x2 - head * Math.cos(ang + spread), y2 - head * Math.sin(ang + spread))
            ctx.closePath()
            ctx.fill()
        }
        ctx.restore()
    }

    function drawText(ctx, t) {
        ctx.save()
        ctx.font = "bold " + t.size + "px sans-serif"
        ctx.textBaseline = "top"
        ctx.lineJoin = "round"
        ctx.lineWidth = Math.max(2, t.size / 6)
        ctx.strokeStyle = (t.color === "#1c1c1e") ? "#ffffff" : "#000000"
        ctx.fillStyle = t.color
        var lines = t.text.split("\n")
        var lh = t.size * 1.25
        for (var i = 0; i < lines.length; i++) {
            ctx.globalAlpha = 0.7
            ctx.strokeText(lines[i], t.x, t.y + i * lh)
            ctx.globalAlpha = 1.0
            ctx.fillText(lines[i], t.x, t.y + i * lh)
        }
        ctx.restore()
    }

    function drawItem(ctx, it) {
        if (it.type === "stroke") drawStroke(ctx, it)
        else if (it.type === "shape") drawShape(ctx, it)
        else if (it.type === "text") drawText(ctx, it)
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.save()
        ctx.scale(fitScale, fitScale)
        for (var i = 0; i < items.length; i++) drawItem(ctx, items[i])
        if (current) drawItem(ctx, current)
        ctx.restore()
    }
}