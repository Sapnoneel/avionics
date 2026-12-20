import QtQuick

//--- BRIGHTNESS ICON (viewfinder brackets + plus -> waxing crescent moon towards the floor, sun at max) ----------------------------------------
//fraction 0..1: brackets spread outwards, plus brightens, diagonal rays grow
//Below moonStart the plus fades while a disc grows and a cut circle slides in, forming a filled crescent by the floor
//Near max the plus crossfades into a filled dot (sun core)
Item {
    id: root
    width: 30
    height: 30

    property real fraction: 0
    property color iconColor: Theme.text

    //--- TUNABLE ----------------------------------------------------
    property real minHalf: 6            //bracket half-extent at 0%
    property real maxHalf: 14           //bracket half-extent at 100%
    property real armLength: 5          //length of each bracket arm
    property real plusArm: 4            //half-length of the plus
    property real rayStart: 5.5         //where the diagonal rays begin
    property real rayMax: 4             //ray length at 100%

    property real moonStart: 0.65       //brightness where the moon starts forming
    property real moonEnd: 0.07         //brightness where it is fully formed (the floor)
    property real moonFadeSpeed: 10     //how fast the moon reaches full opacity after moonStart (higher = appears sooner)
    property real moonRadius: 5.0       //px, outer disc
    property real cutRadius: 4.2        //px, the circle that carves out the crescent
    property real cutOffset: 2.6        //px, final distance of the cut circle's center (smaller = thinner crescent)
    property real sunRadius: 2.2        //px, filled dot at max

    onFractionChanged: canvas.requestPaint()
    onIconColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            let f = Math.max(0, Math.min(1, root.fraction));
            let c = width / 2;
            let h = root.minHalf + f * (root.maxHalf - root.minHalf);
            let a = root.armLength;

            //crossfade amounts - the floor sits at ~0.07, so the moon is fully in by then
            let moonT = Math.max(0, Math.min(1, (root.moonStart - f) / (root.moonStart - root.moonEnd)));
            let sunT = Math.max(0, Math.min(1, (f - 0.9) / 0.08));
            let plusT = (1 - moonT) * (1 - sunT);

            ctx.strokeStyle = root.iconColor;
            ctx.fillStyle = root.iconColor;
            ctx.lineWidth = 1.6;
            ctx.lineCap = "square";

            //corner brackets
            ctx.globalAlpha = 0.55 + 0.45 * f;
            for (let sx = -1; sx <= 1; sx +=2) {
                for (let sy = -1; sy <= 1; sy +=2) {
                    ctx.beginPath();
                    ctx.moveTo(c + sx * h, c + sy * (h - a));
                    ctx.lineTo(c + sx * h, c + sy * h);
                    ctx.lineTo(c + sx * (h - a), c + sy * h);
                    ctx.stroke();
                }
            }

            //plus (fades out towards either extreme)
            if (plusT > 0.01) {
                let p = root.plusArm;
                ctx.globalAlpha = (0.55 + 0.45 * f) * plusT;
                ctx.beginPath();
                ctx.moveTo(c - p, c); ctx.lineTo(c + p, c);
                ctx.moveTo(c, c - p); ctx.lineTo(c, c + p);
                ctx.stroke();
            }

            //moon - disc grows in, then a cut circle slides in from the upper right and carves the crescent
            if (moonT > 0.01) {
                let eased = 1 - Math.pow(1 - moonT, 2);                 //ease-out
                let R = root.moonRadius * (0.75 + 0.25 * moonT);
                let r = root.cutRadius * (0.75 + 0.25 * moonT);
                let farD = R + r + 0.5;                                 //cut circle starts fully outside the disc
                let d = farD + (root.cutOffset - farD) * eased;
                let theta = -Math.PI / 4;                               //cut direction: upper right (canvas y points down)
                let ux = Math.cos(theta), uy = Math.sin(theta);

                ctx.globalAlpha = 0.9 * Math.min(1, moonT * root.moonFadeSpeed);
                ctx.beginPath();
                
                if (d >= R + r - 0.01) {
                    //cut circle not touching yet - plain disc
                    ctx.arc(c, c, R, 0, Math.PI * 2);
                } else {
                    //two-circle intersection: outer (R at center), cut (r at center + d*u)
                    let ix = c + ux * d, iy = c + uy * d;
                    let aa = (R * R - r * r + d * d) / (2 * d);                //distance from the outer center to the chord
                    let hh = Math.sqrt(Math.max(0, R * R - aa * aa));          //half chord length
                    let mx = c + ux * aa, my = c + uy * aa;
                    let nx = -uy, ny = ux;
                    let p1x = mx + nx * hh, p1y = my + ny * hh;
                    let p2x = mx - nx * hh, p2y = my - ny * hh;
                    let alpha = Math.acos(Math.max(-1, Math.min(1, aa / R)));

                    //outer arc the long way around (away from the cut), then back along the cut circle's inner edge
                    ctx.arc(c, c, R, theta + alpha, theta - alpha + Math.PI * 2, false);
                    let psi2 = Math.atan2(p2y - iy, p2x - ix);
                    let psi1 = Math.atan2(p1y - iy, p1x - ix);
                    ctx.arc(ix, iy, r, psi2, psi1, true);
                }
                ctx.closePath();
                ctx.fill();
            }

            //sun core - filled dot, fades in near max
            if (sunT > 0.01) {
                ctx.globalAlpha = sunT;
                ctx.beginPath();
                ctx.arc(c, c, root.sunRadius, 0, Math.PI * 2);
                ctx.fill();
            }

            //diagonal rays - fade/grow in with brightness
            let rl = root.rayMax * f;
            if (rl > 0.3) {
                ctx.globalAlpha = f;
                ctx.lineCap = "square";
                let dd = Math.SQRT1_2;
                for (let sx2 = -1; sx2 <= 1; sx2 += 2) {
                    for (let sy2 = -1; sy2 <= 1; sy2 += 2) {
                        ctx.beginPath();
                        ctx.moveTo(c + sx2 * dd * root.rayStart, c + sy2 * dd * root.rayStart);
                        ctx.lineTo(c + sx2 * dd * (root.rayStart + rl), c + sy2 * dd * (root.rayStart + rl));
                        ctx.stroke();
                    }
                }
            }
            ctx.globalAlpha = 1.0;
        }
    }

    Component.onCompleted: canvas.requestPaint()
}