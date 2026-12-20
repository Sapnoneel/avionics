import QtQuick

//--- LINE SLIDER (vertical, filled from the bottom) ---------------------------------------------
//Gradient fill: lightest thin lines at the bottom -> boldest, brightest lines at the current level; the head row fades in by fractional coverage, so the level moves smoothly instead of popping line by line
//PASS 2: visual only, driven by "fraction" - no mouse yet
Item {
    id: root

    property real fraction: 0          //0..1
    property bool active: true         //false pauses the drift animation (OSD hidden)
    property bool instant: false       //true while dragging (later) - skips the sweep animation

    //--- TUNABLE ---------------------------------------------
    property int rows: 80
    property real fadeRows: 56          //rows over which the gradient runs below the head; larger = gentler fade
    property real headThickness: 2.6    //px, boldest line (at the level)
    property real tailThickness: 0.7    //px, lightest line (bottom)
    property real headAlpha: 1.0
    property real tailAlpha: 0.14
    property real gradientCurve: 1.4    //>1 keeps the bold part tighter near the head
    property color lineColor: Theme.text

    property real padX: 8
    property real padY: 8

    property real animatedFraction: fraction
    Behavior on animatedFraction {
        enabled: !root.instant
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            let fullW = width - root.padX * 2;
            let usableH = height - root.padY * 2;
            let sp = usableH / root.rows;
            let boundary = root.animatedFraction * root.rows;     //counted from the bottom

            ctx.fillStyle = root.lineColor;

            for (let r = 0; r < root.rows; r++) {
                let rb = root.rows - 1 - r;                       //row index from the bottom
                let cover = Math.max(0, Math.min(1, boundary - rb));
                if (cover <= 0) continue;

                //0 at the head, 1 far below it
                let d = Math.max(0, boundary - rb - 1) / root.fadeRows;
                let t = Math.pow(Math.min(1, d), root.gradientCurve);

                let th = root.headThickness - t * (root.headThickness - root.tailThickness);
                let alpha = (root.headAlpha - t * (root.headAlpha - root.tailAlpha)) * cover;

                let y = root.padY + r * sp + sp / 2;
                ctx.globalAlpha = alpha;
                ctx.fillRect(root.padX, y - th / 2, fullW, th);
            }
            ctx.globalAlpha = 1.0;
        }
    }

    onAnimatedFractionChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
    Component.onCompleted: canvas.requestPaint()
}