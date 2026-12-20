import QtQuick

//Pixel-art power/shutdown glyph - circle-with-gap + vertical tick, computed cell-by-cell so grid resolution stays tunable
//Gentle standby brightness pulse when active
Canvas {
    id: root

    property int gridSize: 16
    property color pixelColor: "white"
    property real ringOuter: 6.0
    property real ringInner: 4.3
    property real notchHalfAngleDeg: 25
    property real tickTop: 1.5
    property real tickBottom: 7.0
    property real tickHalfWidth: 0.7

    property bool active: true
    property real pulsePhase: 0
    opacity: 0.65 + 0.35 * (0.5 + 0.5 * Math.sin(pulsePhase * Math.PI * 2))

    NumberAnimation on pulsePhase {
        running: root.active
        from: 0
        to: 1
        duration: 1400
        loops: Animation.Infinite
    }

    width: gridSize * 8
    height: gridSize * 8

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = pixelColor

        var cell = width / gridSize
        var cx = gridSize / 2
        var cy = gridSize / 2 + 0.5

        for (var gy = 0; gy < gridSize; gy++) {
            for (var gx = 0; gx < gridSize; gx++) {
                var dx = gx + 0.5 - cx
                var dy = gy + 0.5 - cy
                var dist = Math.sqrt(dx*dx + dy*dy)
                var angleDeg = Math.atan2(dy, dx) * 180 / Math.PI

                var onRing = dist >= ringInner && dist <= ringOuter
                var inNotch = angleDeg > (-90 - notchHalfAngleDeg) && angleDeg < (-90 + notchHalfAngleDeg)
                var onTick = Math.abs(dx) <= tickHalfWidth && dy >= -(cy - tickTop) && dy <= -(cy - tickBottom)

                if ((onRing && !inNotch) || onTick) {
                    ctx.fillRect(Math.floor(gx*cell), Math.floor(gy*cell), Math.ceil(cell), Math.ceil(cell))
                }
            }
        }
    }

    onGridSizeChanged: requestPaint()
    onPixelColorChanged: requestPaint()
    Component.onCompleted: requestPaint()
}