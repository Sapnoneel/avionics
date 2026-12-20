import QtQuick

//Pixel-art restart glyph - infinity symbol (two joined rings), with a travelling glow that continuously circles the loop
Canvas {
    id: root

    property int gridCols: 24
    property int gridRows: 14
    property int cellPx: 7
    property color pixelColor: "white"
    property real targetWidth: 18           //desired curve width, in grid cells
    property real targetHeight: 7           //desired curve height, in grid cells
    property real strokeThickness: 0.9      //in grid cells - lower = thinner/less chunky
    property real crossingRadius: 0.35      //raw curve units (curve normalized to r<=1) - how close to center counts as "at the crossing"
    property bool flipWeaveDiagonal: false  //swap which diagonal gets the gap if it comes out backwards
    property int sampleSteps: 800

    property bool active: true
    property real sweepPos: 0              //0..1, position along the traversal order
    property real sweepWidth: 0.06         //fraction of total path length that glows
    property color glowColor: "#a36a24"

    NumberAnimation on sweepPos {
        running: root.active
        from: 0
        to: 1
        duration: 1800
        loops: Animation.Infinite
    }

    width: gridCols * cellPx
    height: gridRows * cellPx

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = pixelColor

        var cx = gridCols / 2
        var cy = gridRows / 2
        var tStart = Math.PI / 4            //45deg - lands the sean on the crossing, not mid-lobe

        //Lemniscate of Bernoulli: r^2 = a^2 * cos(2t)
        var rawPts = []
        var maxX = 0, maxY = 0
        for (var i = 0; i < sampleSteps; i++) {
            var t = tStart + (i / sampleSteps) * Math.PI * 2
            var cos2t = Math.cos(2 * t)
            if (cos2t < 0) continue
            var r = Math.sqrt(cos2t)
            var x = r * Math.cos(t)
            var y = r * Math.sin(t)
            rawPts.push({ x: x, y: y, r: r })
            if (Math.abs(x) > maxX) maxX = Math.abs(x)
            if (Math.abs(y) > maxY) maxY = Math.abs(y)
        }

        //Normalizing to exactly fit targetWidth x targetHeight
        var sx = (targetWidth / 2) / maxX
        var sy = (targetHeight / 2) / maxY

        //Splitting into 2 lobes by raw x sign - right lobe = "over", left lobe = "under"
        var drawPts = []
        for (var j = 0; j < rawPts.length; j++) {
            var p = rawPts[j]
            var angleDeg = Math.atan2(p.y, p.x) * 180 / Math.PI
            var angleMod = ((angleDeg % 180) + 180) % 180
            var distTo45 = Math.min(Math.abs(angleMod - 45), 180 - Math.abs(angleMod - 45))
            var distTo135 = Math.min(Math.abs(angleMod - 135), 180 - Math.abs(angleMod - 135))
            var isDiagonalA = distTo45 < distTo135                             //near the 45/225 (upper-right/lower-left) diagonal
            if (flipWeaveDiagonal) isDiagonalA = !isDiagonalA

            var gappedAtCrossing = (p.r < crossingRadius) && !isDiagonalA
            if (gappedAtCrossing) continue                                   //this is the woven "goes behind" gap

            var pos = j / (rawPts.length - 1)                                //this point's place in the continuous traversal
            drawPts.push({ x: cx + p.x * sx, y: cy + p.y * sy, pos: pos })
        }

        for (var gy = 0; gy < gridRows; gy++) {
            for (var gx = 0; gx < gridCols; gx++) {
                var px = gx + 0.5
                var py = gy + 0.5
                var minDist = 999
                var nearestPos = 0
                for (var k = 0; k < drawPts.length; k++) {
                    var dx = px - drawPts[k].x
                    var dy = py - drawPts[k].y
                    var d = Math.sqrt(dx*dx + dy*dy)
                    if (d < minDist) { minDist = d; nearestPos = drawPts[k].pos }
                    if (minDist < strokeThickness) break
                }
                if (minDist <= strokeThickness) {
                    var posDiff = Math.abs(nearestPos - root.sweepPos)
                    posDiff = Math.min(posDiff, 1 - posDiff)               //wrap around the loop
                    ctx.fillStyle = posDiff < root.sweepWidth ? root.glowColor : root.pixelColor
                    ctx.fillRect(gx*cellPx, gy*cellPx, cellPx, cellPx)
                }
            }
        }
    }

    onGridColsChanged: requestPaint()
    onGridRowsChanged: requestPaint()
    onPixelColorChanged: requestPaint()
    onSweepPosChanged: requestPaint()
    Component.onCompleted: requestPaint()
}