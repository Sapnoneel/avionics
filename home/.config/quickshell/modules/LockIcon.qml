import QtQuick

//Pixel-art lock glyph - outline-only rectangle body + U-shaped shackle arc on top. No keyhole
//Gentle dormant brightness pulse when active
Canvas {
    id: root

    property int gridCols: 16
    property int gridRows: 18
    property int cellPx: 7
    property color pixelColor: "white"
    property real targetWidth: 11        //grid cells
    property real targetHeight: 13       //grid cells
    property real strokeThickness: 0.9

    //shape proportions, in normalized -1..1 space (body region)
    property real bodyLeft: -0.9
    property real bodyRight: 0.9
    property real bodyTop: 0.1
    property real bodyBottom: 1.0
    property real shackleLegX: 0.55          //legs sit inward from body edges
    property real shackleArcCenterY: -0.15
    property real shackleRadius: 0.55
    property int arcSteps: 30

    property bool active: true
    property real pulsePhase: 0
    opacity: 0.7 + 0.3 * (0.5 + 0.5 * Math.sin(pulsePhase * Math.PI * 2))

    NumberAnimation on pulsePhase {
        running: root.active
        from: 0
        to: 1
        duration: 1800
        loops: Animation.Infinite
    }

    width: gridCols * cellPx
    height: gridRows * cellPx

    property var outlinePts: buildOutline()

    function buildOutline() {
        var pts = []
        var steps = 30

        function addLine(a, b) {
            for (var i = 0; i <= steps; i++) {
                var t = i / steps
                pts.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t })
            }
        }

        //body rectangle - 4 edges
        addLine({x: bodyLeft,  y: bodyTop},    {x: bodyRight, y: bodyTop})         //top
        addLine({x: bodyRight, y: bodyTop},    {x: bodyRight, y: bodyBottom})      //right
        addLine({x: bodyRight, y: bodyBottom}, {x: bodyLeft,  y: bodyBottom})      //bottom
        addLine({x: bodyLeft,  y: bodyBottom}, {x: bodyLeft,  y: bodyTop})         //left

        //shackle legs (straight, from body top up to where the arc starts)
        addLine({x: -shackleLegX, y: bodyTop}, {x: -shackleLegX, y: shackleArcCenterY})
        addLine({x:  shackleLegX, y: bodyTop}, {x:  shackleLegX, y: shackleArcCenterY})

        //shackle arc - upper semicircle connecting the 2 leg tops
        for (var i = 0; i <= arcSteps; i++) {
            var angle = Math.PI + (i / arcSteps) * Math.PI           //180deg -> 360deg
            pts.push({
                x: Math.cos(angle) * shackleRadius,
                y: shackleArcCenterY + Math.sin(angle) * shackleRadius
            })
        }

        return pts
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = pixelColor

        var cx = gridCols / 2
        var cy = gridRows / 2
        var sx = targetWidth / 2
        var sy = targetHeight / 2

        var drawPts = outlinePts.map(function(p) {
            return { x: cx + p.x * sx, y: cy + p.y * sy }
        })

        for (var gy = 0; gy < gridRows; gy++) {
            for (var gx = 0; gx < gridCols; gx++) {
                var px = gx + 0.5, py = gy + 0.5
                var minDist = 999
                for (var k = 0; k < drawPts.length; k++) {
                    var dx = px - drawPts[k].x
                    var dy = py - drawPts[k].y
                    var d = Math.sqrt(dx*dx + dy*dy)
                    if (d < minDist) minDist = d
                    if (minDist < strokeThickness) break
                }
                if (minDist <= strokeThickness) {
                    ctx.fillRect(gx*cellPx, gy*cellPx, cellPx, cellPx)
                }
            }
        }
    }

    onPixelColorChanged: requestPaint()
    Component.onCompleted: requestPaint()
}