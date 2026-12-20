import QtQuick

//--- PARTICLE DISINTEGRATOR/INTEGRATOR SLIDER ------------------------------------
//Reads "fraction" (0-1) as a dot-grid: solid/dense left of the fraction boundary, frays into jittered/sparse dots right at the boundary, near-empty scatter beyond -
//mirroring my design dense-grid -> fragmentation-zone -> scattered-dust look
//PASS 2: static visual only, driven by "fraction" prop - sucess
//PASS 2.5: adding fake-depth shading (per-particle z) + continuous drift animation for a "flowing dust" feel - sucess
//No drag/mouse yet - Pass  3
Item {
    id: root

    property real fraction: 0          //0..1, set by whoever embeds this
    property bool muted: false         //when true, renders as if fraction were 0
    property bool active: true         //set false to pause the drift animation (ex: while OSD is hidden) - saves CPU
    property bool instant: false       //true while actively dragging - skips the sweep animation so dots track the cursor 1:1, no lag

    //--- TUNABLE - all first-guess values, adjusting after seeing it render for real ----------------------
    property int cols: 40
    property int rows: 4
    property real bandHalf: 4              //columns wide (half-width) of the fray/transition zone
    property real sparseDrawChance: 0.22   //odds a dot beyond the boundary still draws at all
    property real maxJitter: 5             //px, max random offset in the fray/sparse zones
    property real driftDuration: 4000      //ms per full drift cycle
    property real driftStrength: 0.6       //multiplier on how far drift pushes dots

    //Canvas's padX/padY made as root-level properties so the drag MouseArea in VolumeOSD.qml can map cursor position to the actual dot-grid bounds, not the full box including the empty padding margin
    property real padX: 14
    property real padY: 10

    //Smooths sudden jumps (drag steps, hotkey taps) into a short sweep instead of an snap
    property real animatedFraction: muted ? 0 : fraction
    Behavior on animatedFraction {
        enabled: !root.instant
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    //Continuously cycling phase - drives the gentle drift motion. Per-particle phaseOffset (in seeds) keeps dots from moving in lockstep
    property real driftPhase: 0
    NumberAnimation on driftPhase {
        running: root.active
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: root.driftDuration
    }
    onDriftPhaseChanged: canvas.requestPaint()

    //Per-particle stable random data, generated once - dots don't reshuffle every repaint, only their draw-state (visible/opacity/jitter) changes as the boundary moves through them
    property var seeds: []

    function regenSeeds() {
        let arr = [];
        for (let i = 0; i < cols * rows; i++) {
            arr.push({
                jx: (Math.random() - 0.5) * 2,
                jy: (Math.random() - 0.5) * 2,
                rnd: Math.random(),
                sizeVar: 0.7 + Math.random() * 0.6,
                z: Math.random(),                         //fake depth: 0 = further/dimmer/smaller, 1 = closer/brighter/bigger
                phaseOffset: Math.random() * Math.PI * 2  //per-particle drift offset so motion isn't uniform
            });
        }
        seeds = arr;
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            if (root.seeds.length !== root.cols * root.rows) return;

            let usableW = width - root.padX * 2;
            let usableH = height - root.padY * 2;
            let sapcingX = usableW / root.cols;
            let sapcingY = usableH / root.rows;
            let boundaryCol = root.animatedFraction * root.cols;

            for (let r = 0; r < root.rows; r++) {
                for (let c = 0; c < root.cols; c++) {
                    let s = root.seeds[r * root.cols + c];
                    let dist = c - boundaryCol;

                    let baseX = root.padX + c * sapcingX + sapcingX / 2;
                    let baseY = root.padY + r * sapcingY + sapcingY / 2;

                    let drawIt = true;
                    let opacity = 1.0;
                    let sizeMul = 1.0;
                    let jitterAmt = 0;

                    if (dist < -root.bandHalf) {
                        //solid zone
                        opacity = 1.0; sizeMul = 1.0; jitterAmt = 0;
                    } else if (dist > root.bandHalf) {
                        //sparse zone - mostly skipped, tiny + faint when drawn
                        drawIt = s.rnd < root.sparseDrawChance;
                        opacity = 0.35; sizeMul = 0.55; jitterAmt = root.maxJitter;
                    } else {
                        //transition band - interpolate across it
                        let t = (dist + root.bandHalf) / (root.bandHalf * 2);
                        drawIt = s.rnd < (1.0 - t) + root.sparseDrawChance * t;
                        opacity = 1.0 - t * 0.65;
                        sizeMul = 1.0 - t * 0.45;
                        jitterAmt = root.maxJitter * t;
                    }

                    if (!drawIt) continue;

                    //Fake depth shading - stable per-particle, not tied to zone
                    let depthSize = 0.7 + s.z * 0.6;
                    let depthAlpha = 0.55 + s.z * 0.45;

                    //Continuous drift - gentle everywhere (baseline), stronger in fray/sparse zones (rides on jitterAmt)
                    let driftAmt = (jitterAmt + 0.6) * root.driftStrength;
                    let driftX = Math.sin(root.driftPhase + s.phaseOffset) * driftAmt;
                    let driftY = Math.cos(root.driftPhase * 0.8 + s.phaseOffset) * driftAmt;

                    let dx = baseX + s.jx * jitterAmt + driftX;
                    let dy = baseY + s.jy * jitterAmt + driftY;
                    let radius = 1.6 * sizeMul * s.sizeVar * depthSize;

                    ctx.globalAlpha = opacity * depthAlpha;
                    ctx.fillStyle = dist < -root.bandHalf ? Theme.textMain : Theme.textMuted;
                    ctx.beginPath();
                    ctx.arc(dx, dy, radius, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
            ctx.globalAlpha = 1.0;
        }
    }

    onAnimatedFractionChanged: canvas.requestPaint()
    onMutedChanged: canvas.requestPaint()
    Component.onCompleted: {
        regenSeeds();
        canvas.requestPaint();
    }
}