import QtQuick

//--- CLIPBOARD FRAME --------------------------------------------------
//HUD panel body: dark fill, notched top-left / bottom-right corners, 1px accent outline, and small crosshair-style corner brackets on the 2 square corners
Item {
    id: frame

    property color accentColor: Theme.hud
    property color fillColor: Theme.hudDeep
    property color bracketColor: Theme.hudText
    property real notch: 14

    onAccentColorChanged: canvas.requestPaint()
    onFillColorChanged: canvas.requestPaint()
    onBracketColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            var w = width
            var h = height
            var n = frame.notch

            //notched body
            ctx.beginPath()
            ctx.moveTo(n + 0.5, 0.5)
            ctx.lineTo(w - 0.5, 0.5)
            ctx.lineTo(w - 0.5, h - n - 0.5)
            ctx.lineTo(w - n - 0.5, h - 0.5)
            ctx.lineTo(0.5, h - 0.5)
            ctx.lineTo(0.5, n + 0.5)
            ctx.closePath()
            ctx.fillStyle = Qt.rgba(frame.fillColor.r, frame.fillColor.g, frame.fillColor.b, 0.95)
            ctx.fill()
            ctx.strokeStyle = frame.accentColor
            ctx.lineWidth = 1
            ctx.stroke()

            //corner brackets (top-right and bottom-left only - the other two corners are notched)
            var b = 12
            var o = 5
            ctx.strokeStyle = frame.bracketColor
            ctx.lineWidth = 2
            ctx.beginPath()
            ctx.moveTo(w - o - b, o)
            ctx.lineTo(w - o, o)
            ctx.lineTo(w - o, 0 + b)
            ctx.moveTo(o, h - o - b)
            ctx.lineTo(o, h - o)
            ctx.lineTo(o + b, h - o)
            ctx.stroke()
        }
    }
}