import QtQuick

Item {
    id: backdrop
    property color dotColor: Theme.ink
    property real dotOpacity: 0.10
    property real spacing: 34

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height

            ctx.fillStyle = backdrop.dotColor
            ctx.globalAlpha = backdrop.dotOpacity
            for (var gx = backdrop.spacing / 2; gx < w; gx += backdrop.spacing) {
                for (var gy = backdrop.spacing / 2; gy < h; gy += backdrop.spacing) {
                    ctx.beginPath()
                    ctx.arc(gx, gy, 1.0, 0, Math.PI * 2)
                    ctx.fill()
                }
            }
            ctx.globalAlpha = 1.0
        }
    }

    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onDotColorChanged: canvas.requestPaint()
}