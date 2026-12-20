import QtQuick

//Pixel-art circuit board background, full-bleed
//Chip footprints have pins on all four sides, short dense "bus" trace clusters route locally between nearby components, and corner mounting holes added.
Item {
    id: root

    property color bgColor: Theme.pcbBg
    property color traceColor: Theme.pcbTrace
    property color componentColor: Theme.pcbPart
    property color socketColor: Theme.pcbSocket
    property color glowColor: Theme.pcbGlow
    property real glowRadius: 0
    property int cellPx: 6
    property real socketWidthFrac: 0.115
    property real socketHeightFrac: 0.167

    Rectangle { anchors.fill: parent; color: root.bgColor }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            var cx = w/2, cy = h/2
            var cp = root.cellPx
            var sw = w * socketWidthFrac
            var sh = h * socketHeightFrac

            function P(fx, fy) { return { x: fx * w, y: fy * h } }
            function pickColor(px, py, baseColor) {
                var dx = px - cx, dy = py - cy
                return Math.sqrt(dx*dx + dy*dy) <= root.glowRadius ? root.glowColor : baseColor
            }

            function drawSeg(a, b, baseColor) {
                var x0 = Math.round(a.x / cp) * cp, y0 = Math.round(a.y / cp) * cp
                var x1 = Math.round(b.x / cp) * cp, y1 = Math.round(b.y / cp) * cp
                if (x0 === x1) {
                    var yS = Math.min(y0, y1), yE = Math.max(y0, y1)
                    for (var y = yS; y <= yE; y += cp) { ctx.fillStyle = pickColor(x0 + cp / 2, y + cp / 2, baseColor); ctx.fillRect(x0, y, cp, cp) }
                } else {
                    var xS = Math.min(x0, x1), xE = Math.max(x0, x1)
                    for (var x = xS; x <= xE; x += cp) { ctx.fillStyle = pickColor(x + cp / 2, y0 + cp / 2, baseColor); ctx.fillRect(x, y0, cp, cp) }
                }
            }
            function path(pts) {
                for (var i = 0; i < pts.length-1; i++) drawSeg(pts[i], pts[i+1], root.traceColor)
            }
            function busPath(pts, count, gap) {
                var dirx = pts[pts.length-1].x - pts[0].x
                var diry = pts[pts.length-1].y - pts[0].y
                var len = Math.sqrt(dirx*dirx + diry*diry) || 1
                var perpx = -diry / len, perpy = dirx / len
                for (var i = 0; i < count; i++) {
                    var offset = (i - (count-1)/2) * gap
                    var shifted = pts.map(function(p){ return {x: p.x + perpx * offset, y: p.y + perpy * offset} })
                    path(shifted)
                }
            }
            function componentAllSides(fx, fy, cwF, chF, pins) {
                var x = fx*w, y = fy*h, cw = cwF*w, ch = chF*h
                for (var px = x; px <= x+cw; px += cp) {
                    ctx.fillStyle = pickColor(px + cp / 2, y + cp / 2, root.componentColor); ctx.fillRect(px, y, cp, cp)
                    ctx.fillStyle = pickColor(px + cp / 2, y + ch + cp / 2, root.componentColor); ctx.fillRect(px, y+ch, cp, cp)                }
                for (var py = y; py <= y+ch; py += cp) {
                    ctx.fillStyle = pickColor(x + cp / 2, py + cp / 2, root.componentColor); ctx.fillRect(x, py, cp, cp)
                    ctx.fillStyle = pickColor(x + cw+ cp / 2, py + cp / 2, root.componentColor); ctx.fillRect(x+cw, py, cp, cp)                }
                for (var i = 0; i < pins; i++) {
                    var t = (i + 1) / (pins + 1)
                    var px2 = x + t * cw, py2 = y + t * ch
                    ctx.fillStyle = pickColor(px2+cp/2, y-cp/2, root.componentColor); ctx.fillRect(px2, y-cp, cp, cp)
                    ctx.fillStyle = pickColor(px2+cp/2, y+ch+cp/2, root.componentColor); ctx.fillRect(px2, y+ch, cp, cp)
                    ctx.fillStyle = pickColor(x-cp/2, py2+cp/2, root.componentColor); ctx.fillRect(x-cp, py2, cp, cp)
                    ctx.fillStyle = pickColor(x+cw+cp/2, py2+cp/2, root.componentColor); ctx.fillRect(x+cw, py2, cp, cp)
                }
            }
            function mountingHole(fx, fy, rPx) {
                var ccx = fx * w, ccy = fy * h
                ctx.fillStyle = root.componentColor
                var minGx = Math.floor((ccx - rPx) / cp) * cp, maxGx = Math.ceil((ccx + rPx) / cp) * cp
                var minGy = Math.floor((ccy - rPx) / cp) * cp, maxGy = Math.ceil((ccy + rPx) / cp) * cp
                for (var y = minGy; y <= maxGy; y += cp) {
                    for (var x = minGx; x <= maxGx;x += cp) {
                        var dx = (x + cp / 2) - ccx, dy = (y + cp / 2) - ccy
                        var d = Math.sqrt(dx*dx + dy*dy)
                        if (d >= rPx - cp * 1.2 && d <= rPx) ctx.fillRect(x, y, cp, cp)
                    }
                }
            }

            var socketTop    = { x: cx, y: cy - sh/2 }
            var socketBottom = { x: cx, y: cy + sh/2 }
            var socketLeft   = { x: cx - sw/2, y: cy }
            var socketRight  = { x: cx + sw/2, y: cy }

            //backbone arms from socket to component clusters
            path([socketTop,    P(0.5, 0.28), P(0.22, 0.28), P(0.22, 0.06)])
            path([socketTop,    P(0.5, 0.30), P(0.78, 0.30), P(0.78, 0.08)])
            path([socketBottom, P(0.5, 0.74), P(0.20, 0.74), P(0.20, 0.90)])
            path([socketBottom, P(0.5, 0.72), P(0.80, 0.72), P(0.80, 0.92)])
            path([socketLeft,   P(0.30, 0.5), P(0.30, 0.22), P(0.06, 0.22)])
            path([socketLeft,   P(0.28, 0.5), P(0.28, 0.80), P(0.05, 0.80)])
            path([socketRight,  P(0.70, 0.5), P(0.70, 0.20), P(0.94, 0.20)])
            path([socketRight,  P(0.72, 0.5), P(0.72, 0.82), P(0.95, 0.82)])

            //branches off existing junctions (creates real T-junctions, not just single runs)
            path([P(0.5,0.28), P(0.5,0.15), P(0.40,0.15), P(0.40,0.06)])
            path([P(0.5,0.30), P(0.6,0.30), P(0.6,0.15), P(0.65,0.15)])
            path([P(0.5,0.74), P(0.5,0.85), P(0.42,0.85), P(0.42,0.93)])
            path([P(0.5,0.72), P(0.58,0.72), P(0.58,0.85), P(0.65,0.85)])
            path([P(0.30,0.5), P(0.15,0.5), P(0.15,0.4)])
            path([P(0.28,0.5), P(0.15,0.6), P(0.10,0.6)])
            path([P(0.70,0.5), P(0.85,0.5), P(0.85,0.4)])
            path([P(0.72,0.5), P(0.85,0.6), P(0.90,0.6)])

            //direct component-to-component connections (top, bottom, sides)
            path([P(0.30,0.06), P(0.30,0.14), P(0.65,0.14), P(0.65,0.08)])
            path([P(0.28,0.90), P(0.28,0.82), P(0.70,0.82), P(0.70,0.92)])
            path([P(0.06,0.20), P(0.14,0.20), P(0.14,0.58), P(0.06,0.58)])
            path([P(0.94,0.22), P(0.86,0.22), P(0.86,0.60), P(0.94,0.60)])

            //filler routing loops in otherwise-empty mid zones
            path([P(0.35,0.40), P(0.45,0.40), P(0.45,0.60), P(0.35,0.60), P(0.35,0.45)])
            path([P(0.60,0.38), P(0.60,0.46), P(0.68,0.46), P(0.68,0.38), P(0.64,0.38)])
            path([P(0.38,0.62), P(0.38,0.68), P(0.44,0.68)])
            path([P(0.15,0.35), P(0.22,0.35), P(0.22,0.42)])
            path([P(0.85,0.42), P(0.78,0.42), P(0.78,0.35)])

            //dense local bus clusters near each component group
            busPath([P(0.19,0.055), P(0.06,0.055)], 3, cp*1.5)
            busPath([P(0.75,0.075), P(0.90,0.075)], 3, cp*1.5)
            busPath([P(0.17,0.93), P(0.10,0.93)], 3, cp*1.5)
            busPath([P(0.77,0.95), P(0.90,0.95)], 3, cp*1.5)
            busPath([P(0.045,0.155), P(0.045,0.25)], 3, cp*1.5)
            busPath([P(0.95,0.165), P(0.95,0.26)], 3, cp*1.5)
            busPath([P(0.045,0.645), P(0.045,0.74)], 3, cp*1.5)
            busPath([P(0.95,0.665), P(0.95,0.76)], 3, cp*1.5)

            componentAllSides(0.19, 0.03, 0.07, 0.025, 3)
            componentAllSides(0.75, 0.05, 0.06, 0.025, 3)
            componentAllSides(0.17, 0.905, 0.07, 0.025, 3)
            componentAllSides(0.77, 0.925, 0.07, 0.025, 3)
            componentAllSides(0.02, 0.13, 0.045, 0.05, 2)
            componentAllSides(0.925, 0.14, 0.045, 0.05, 2)
            componentAllSides(0.02, 0.62, 0.045, 0.05, 2)
            componentAllSides(0.925, 0.64, 0.045, 0.05, 2)
            componentAllSides(0.37, 0.02, 0.05, 0.02, 2)
            componentAllSides(0.57, 0.955, 0.05, 0.02, 2)

            mountingHole(0.025, 0.025, w*0.012)
            mountingHole(0.975, 0.025, w*0.012)
            mountingHole(0.025, 0.975, w*0.012)
            mountingHole(0.975, 0.975, w*0.012)

            //socket border pins (reads as a chip footprint, not just a box)
            ctx.fillStyle = root.socketColor
            var sx = cx - sw / 2, sy = cy - sh / 2
            for (var sxp = sx; sxp <= sx + sw; sxp += cp) { ctx.fillRect(sxp, sy, cp, cp); ctx.fillRect(sxp, sy + sh, cp, cp) }
            for (var syp = sy; syp <= sy + sh; syp += cp) { ctx.fillRect(sx, syp, cp, cp); ctx.fillRect(sx + sw, syp, cp, cp) }
            for (var i = 0; i < 6; i++) {
                var t = (i + 1) / 7
                ctx.fillRect(sx + t * sw, sy - cp, cp, cp)
                ctx.fillRect(sx + t * sw, sy + sh, cp, cp)
                ctx.fillRect(sx - cp, sy + t * sh, cp, cp)
                ctx.fillRect(sx + sw, sy + t * sh, cp, cp)
            }
        }
    }

    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onGlowRadiusChanged: canvas.requestPaint()
    onGlowColorChanged: canvas.requestPaint()
    onTraceColorChanged: canvas.requestPaint()
    onComponentColorChanged: canvas.requestPaint()
    onSocketColorChanged: canvas.requestPaint()
}