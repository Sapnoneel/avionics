import QtQuick

//Pixel-art sleep glyph - animated hourglass: sand drains from top chamber into bottom chamber on a loop, with a falling grain in neck
Canvas {
    id: root

    property int gridCols: 16
    property int gridRows: 22
    property int cellPx: 7
    property color glassColor: "white"
    property color sandColor: "white"
    property real targetWidth: 10          //grid cells, normalized shape width
    property real targetHeight: 16         //grid cells, normalized shape height
    property real strokeThickness: 0.9
    property bool active: true             //bind to menu visibility later, pauses animation when off

    property real drainProgress: 0         //0 = full at top, 1 = fully drained to bottom
    property real grainPhase: 0            //0..1, one falling grain per cycle

    NumberAnimation on drainProgress {
        running: root.active
        from: 0; to: 1
        duration: 4000
        loops: Animation.Infinite
    }
    NumberAnimation on grainPhase {
        running: root.active
        from: 0; to: 1
        duration: 350
        loops: Animation.Infinite
    }

    width: gridCols * cellPx
    height: gridRows * cellPx

    //Outline: top-left, top-right, neck(center), bottom-left, bottom-right corners, in normalized -1..1 space
    property var outlinePts: buildOutline()

    function buildOutline() {
        var segs = [
            [{x:-1,y:-1},{x:1,y:-1}],        //top bar
            [{x:-1,y:-1},{x:0,y:0}],         //upper-left diagonal
            [{x:1,y:-1},{x:0,y:0}],          //upper-right diagonal
            [{x:0,y:0},{x:-1,y:1}],          //lower-left diagonal
            [{x:0,y:0},{x:1,y:1}],           //lower-right diagonal
            [{x:-1,y:1},{x:1,y:1}]           //bottom bar
        ]
        var pts = []
        var steps = 40
        for (var s = 0; s < segs.length; s++) {
            var a = segs[s][0], b = segs[s][1]
            for (var i = 0; i <= steps; i++) {
                var t = i / steps
                pts.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t })
            }
        }
        return pts
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()

        var cx = gridCols / 2
        var cy = gridRows / 2
        var sx = targetWidth / 2
        var sy = targetHeight / 2

        var sandTopLevel = -1 + drainProgress        //-1 (full) -> 0 (empty)
        var sandBottomLevel = drainProgress          //0 (empty) -> 1 (full)

        var grainY = -0.15 + grainPhase * 0.3        //falls through neck

        //outline points in grid space
        var glassPts = outlinePts.map(function(p) {
            return { x: cx + p.x * sx, y: cy + p.y * sy }
        })

        for (var gy = 0; gy < gridRows; gy++) {
            for (var gx = 0; gx < gridCols; gx++) {
                var px = gx + 0.5, py = gy + 0.5
                var nx = (px - cx) / sx
                var ny = (py - cy) / sy

                var inTopSand = ny <= 0 && ny >= sandTopLevel && Math.abs(nx) <= -ny
                var inBottomSand = ny >= 0 && ny <= sandBottomLevel && Math.abs(nx) <= ny
                var inGrain = Math.abs(nx) < 0.12 && Math.abs(ny - grainY) < 0.1

                if (inTopSand || inBottomSand || inGrain) {
                    ctx.fillStyle = sandColor
                    ctx.fillRect(gx*cellPx, gy*cellPx, cellPx, cellPx)
                    continue
                }

                var minDist = 999
                for (var k = 0; k < glassPts.length; k++) {
                    var dx = px - glassPts[k].x
                    var dy = py - glassPts[k].y
                    var d = Math.sqrt(dx*dx + dy*dy)
                    if (d < minDist) minDist = d
                    if (minDist < strokeThickness) break
                }
                if (minDist <= strokeThickness) {
                    ctx.fillStyle = glassColor
                    ctx.fillRect(gx*cellPx, gy*cellPx, cellPx, cellPx)
                }
            }
        }
    }

    onDrainProgressChanged: requestPaint()
    onGrainPhaseChanged: requestPaint()
    Component.onCompleted: requestPaint()
}