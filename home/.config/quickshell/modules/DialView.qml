import QtQuick

//--- DIAL VIEW ---------------------------------------------
//A rolling drum: items sit on a ring around a core, the ring turns so the selected item faces right
//items: [{ key, label, sub, level (0..1), kind ("active" | "known" | "new"), aps: [{ signal, freq, inuse }] }]
//trace: recent live signal samples (0..1), oldest first, drawn as a ring of spikes inside the drum
//Children declared inside DialView go into the card area (shown while `opened`)
Item {
    id: dial
    clip: true

    property var items: []
    property var trace: []
    property int raw: 0                 //selected index (the drum target)
    property bool opened: false         //card open
    property bool online: true          //core pings while true
    property bool scanning: false       //sonar sweep inside the ring
    property string coreTitle: ""
    property string coreSub: ""
    default property alias card: cardHost.data

    //--- geometry (px)
    readonly property real cx: 170
    readonly property real cy: height / 2
    readonly property real ringR: 190
    readonly property real barMax: 56
    readonly property real labelR: ringR + barMax + 24
    readonly property real coreR: 24
    readonly property real visDeg: 48                  //labels fade out beyond this angle
    readonly property int traceN: 90

    readonly property int n: items.length
    readonly property real stepDeg: n > 0 ? Math.min(14, 360 / n) : 14
    readonly property real stepRad: stepDeg * Math.PI / 180
    readonly property int cur: n > 0 ? Math.max(0, Math.min(n - 1, raw)) : 0
    readonly property var curItem: n > 0 ? items[cur] : null
    property string currentKey: ""
    property real pos: raw                     //animated position of the drum
    property real openT: opened ? 1 : 0
    property real wheelAcc: 0

    Behavior on pos {
        NumberAnimation {
            duration: 440
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveOut
        }
    }
    Behavior on openT {
        NumberAnimation {
            duration: Theme.durSlow
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveOut
        }
    }

    function colorOf(kind) {
        return kind === "active" ? Theme.accent : (kind === "known" ? Theme.text : Theme.textMuted)
    }
    function go(i) {
        if (n === 0 || opened) return
        raw = Math.max(0, Math.min(n - 1, i))
        currentKey = items[cur].key
    }
    function step(d) { go(cur + d) }
    function toggleOpen() {
        if (n > 0) opened = !opened
    }

    //keeps the same item selected when the list changes under us (rescan, connect, reorder)
    function syncItems() {
        var len = items.length            //read directly: `n` can still be stale while this handler runs
        if (len === 0) {
            currentKey = ""
            opened = false
            canvas.requestPaint()
            return
        }
        var idx = -1
        for (var i = 0; i < len; i++) {
            if (items[i] && items[i].key === currentKey) { idx = i; break }
        }
        if (idx < 0) {
            if (currentKey !== "") opened = false
            idx = Math.max(0, Math.min(raw, len - 1))
        }
        raw = idx
        currentKey = items[idx].key
        canvas.requestPaint()
    }
    onItemsChanged: syncItems()
    onTraceChanged: traceCanvas.requestPaint()
    Component.onCompleted: syncItems()

    Connections {
        target: Theme
        function onAccentChanged() { canvas.requestPaint(); traceCanvas.requestPaint() }
        function onTextChanged() { canvas.requestPaint() }
        function onTextMutedChanged() { canvas.requestPaint(); traceCanvas.requestPaint() }
    }

    //wheel turns the drum
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (w) => {
            dial.wheelAcc += w.angleDelta.y
            while (dial.wheelAcc >= 120) { dial.step(-1); dial.wheelAcc -= 120 }
            while (dial.wheelAcc <= -120) { dial.step(1); dial.wheelAcc += 120 }
        }
    }

    //--- the drum: ring, gauge, ticks, access-point spikes and the mesh; Drawn once, then only rotated
    Item {
        id: drum
        width: (dial.ringR + dial.barMax + 16) * 2
        height: width
        x: dial.cx - width / 2
        y: dial.cy - height / 2
        rotation: -dial.pos * dial.stepDeg

        Canvas {
            id: canvas
            anchors.fill: parent

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var c = width / 2
                var R = dial.ringR
                var bm = dial.barMax
                var items = dial.items
                var n = items.length
                var sr = dial.stepRad
                function col(cc, a) { return Qt.rgba(cc.r, cc.g, cc.b, a) }
                function pt(a, r) { return { x: c + Math.cos(a) * r, y: c + Math.sin(a) * r } }
                function circle(r, a) {
                    ctx.strokeStyle = col(Theme.textMuted, a)
                    ctx.beginPath()
                    ctx.arc(c, c, r, 0, 2 * Math.PI)
                    ctx.stroke()
                }

                //rings
                ctx.lineWidth = 1
                circle(R, 0.55)
                circle(R - 10, 0.2)
                circle(R - 24, 0.12)
                circle(R * 0.5, 0.2)

                //outer gauge ring: fine ticks every 2 degrees, long every 10
                var G = R + bm + 8
                circle(G, 0.3)
                ctx.strokeStyle = col(Theme.textMuted, 0.35)
                ctx.beginPath()
                for (var g = 0; g < 180; g++) {
                    var ga = g * Math.PI / 90
                    var gl = (g % 5 === 0) ? 7 : 3
                    ctx.moveTo(c + Math.cos(ga) * G, c + Math.sin(ga) * G)
                    ctx.lineTo(c + Math.cos(ga) * (G + gl), c + Math.sin(ga) * (G + gl))
                }
                ctx.stroke()

                //slots ticks: one long per slot, two short in between
                var slots = Math.floor(2 * Math.PI / sr)
                ctx.strokeStyle = col(Theme.textMuted, 0.4)
                ctx.beginPath()
                for (var s = 0; s < slots * 5; s++) {
                    var a = s * sr / 5
                    var len = (s % 5 === 0) ? 9 : 3
                    ctx.moveTo(c + Math.cos(a) * (R - len), c + Math.sin(a) * (R - len))
                    ctx.lineTo(c + Math.cos(a) * R, c + Math.sin(a) * R)
                }
                ctx.stroke()
                if (n === 0) return

                //one tip per access point (a network without scan data gets a single tip)
                var tips = []
                for (var k = 0; k < n; k++) {
                    var aps = items[k].aps || []
                    var m = aps.length
                    var gap = Math.min(0.045, sr * 0.7 / Math.max(1, m))
                    if (m === 0) {
                        tips.push({ a: k * sr, s: items[k].level, kind: items[k].kind, inuse: false, band5: true, single: true })
                    } else {
                        for (var j = 0; j < m; j++) {
                            tips.push({
                                a: k * sr + (j - (m - 1) / 2) * gap,
                                s: aps[j].signal,
                                kind: items[k].kind,
                                inuse: aps[j].inuse,
                                band5: aps[j].freq >= 4900,
                                single: false
                            })
                        }
                    }
                }
                var A = tips.length

                //mesh; hairline cords bowing toward the centre, brighter between strong access points
                if (A > 2) {
                    ctx.lineWidth = 1
                    for (var i = 0; i < A; i++) {
                        var partners = []
                        if (A <= 18) {
                            for (var q = i + 1; q < A; q++) partners.push(q)
                        } else {
                            for (var z = 1; z <= 8; z++) partners.push((i + z * 5 + (i % 3)) % A)
                        }
                        for (var pi = 0; pi < partners.length; pi++) {
                            var jj = partners[pi]
                            if (jj === i) continue
                            var ti = tips[i]
                            var tj = tips[jj]
                            var p1 = pt(ti.a, R - 2)
                            var p2 = pt(tj.a, R - 2)
                            ctx.strokeStyle = col(Theme.text, 0.05 + 0.2 * Math.min(ti.s, tj.s))
                            ctx.beginPath()
                            ctx.moveTo(p1.x, p1.y)
                            ctx.quadraticCurveTo(c + (p1.x + p2.x - 2 * c) * 0.2, c + (p1.y + p2.y - 2 * c) * 0.2, p2.x, p2.y)
                            ctx.stroke()
                        }
                    }
                }

                //spikes: length = signal; 5 GHz solid, 2.4 GHz dimmer; the in-use access point also gets a cord to the core
                for (var t = 0; t < A; t++) {
                    var tp = tips[t]
                    var inner = R + 3
                    var outer = inner + Math.max(3, tp.s * bm)
                    var ca = Math.cos(tp.a)
                    var sa = Math.sin(tp.a)
                    var base = tp.kind === "active" ? Theme.accent : (tp.kind === "known" ? Theme.text : Theme.textMuted)
                    var alpha = (tp.kind === "active" ? 1 : (tp.kind === "known" ? 0.85 : 0.6)) * (tp.band5 ? 1 : 0.65)
                    if (tp.inuse) alpha = 1
                    ctx.lineWidth = tp.inuse ? 2.5 : (tp.single ? 2 : 1.4)
                    ctx.strokeStyle = col(base, alpha)
                    ctx.beginPath()
                    ctx.moveTo(c + ca * inner, c + sa * inner)
                    ctx.lineTo(c + ca * outer, c + sa * outer)
                    ctx.stroke()
                    if (tp.inuse) {
                        ctx.lineWidth = 1.5
                        ctx.strokeStyle = col(Theme.accent, 0.7)
                        ctx.beginPath()
                        ctx.moveTo(c + ca * (R - 2), c + sa * (R - 2))
                        ctx.lineTo(c + ca * (dial.coreR + 3), c + sa * (dial.coreR + 3))
                        ctx.stroke()
                    }
                }
            }
        }
    }

    //--- live trace ring: the last samples of your signal as radial spikes (newest where the ring closes)
    Canvas {
        id: traceCanvas
        width: (dial.ringR * 0.55 + 50) * 2
        height: width
        x: dial.cx - width / 2
        y: dial.cy - height / 2

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var c = width / 2
            var r0 = dial.ringR * 0.55
            var tr = dial.trace
            var N = dial.traceN
            var step = 2 * Math.PI / N
            ctx.lineWidth = 1
            ctx.strokeStyle = Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.25)
            ctx.beginPath()
            ctx.arc(c, c, r0, 0, 2 * Math.PI)
            ctx.stroke()
            ctx.lineWidth = 1.5
            for (var i = 0; i < tr.length; i++) {
                var a = -Math.PI / 2 + (i + (N - tr.length)) * step
                var f = (i + 1) / tr.length
                var len = 4 + tr[i] * 44
                ctx.strokeStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12 + 0.75 * f)
                ctx.beginPath()
                ctx.moveTo(c + Math.cos(a) * r0, c + Math.sin(a) * r0)
                ctx.lineTo(c + Math.cos(a) * (r0 + len), c + Math.sin(a) * (r0 + len))
                ctx.stroke()
            }
        }
    }

    //--- sonar sweep while scanning
    Item {
        x: dial.cx
        y: dial.cy
        width: 0
        height: 0
        visible: dial.scanning && dial.visible
        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: 2600
            loops: Animation.Infinite
            running: dial.scanning && dial.visible
        }
        Rectangle {
            x: dial.coreR
            y: -1
            width: dial.ringR - dial.coreR - 4
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0) }
                GradientStop { position: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7) }
            }
        }
    }

    //--- selected spoke: highlighted spike, cord to the core, travelling pulse, leader line to the label
    Item {
        id: sel
        visible: dial.n > 0
        readonly property color col: dial.curItem ? dial.colorOf(dial.curItem.kind) : Theme.accent

        Rectangle {
            id: barRect
            x: dial.cx + dial.ringR + 3
            y: dial.cy - 1.5
            height: 3
            width: Math.max(4, (dial.curItem ? dial.curItem.level : 0) * dial.barMax)
            color: sel.col
            Behavior on width {
                NumberAnimation {
                    duration: Theme.durPage
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.curveOut
                }
            }
        }
        Rectangle {
            x: dial.cx + dial.coreR
            y: dial.cy - 1
            width: dial.ringR - dial.coreR
            height: 2
            color: Qt.rgba(sel.col.r, sel.col.g, sel.col.b, 0.5)
        }
        Rectangle {
            id: pulse
            y: dial.cy - 1
            width: 26
            height: 2
            color: sel.col
            SequentialAnimation on x {
                loops: Animation.Infinite
                running: dial.visible && dial.n > 0
                NumberAnimation {
                    from: dial.cx + dial.coreR
                    to: dial.cx + dial.ringR - 26
                    duration: 1100
                    easing.type: Easing.InOutSine
                }
                PauseAnimation { duration: 500 }
            }
        }
        Rectangle {
            x: barRect.x + barRect.width + 5
            y: dial.cy - 0.5
            height: 1
            width: Math.max(0, dial.cx + dial.labelR - 8 - x)
            color: Theme.textMuted
            opacity: 0.5 * (1 - dial.openT)
        }
    }

    //--- core: this device
    Item {
        id: core
        x: dial.cx - dial.coreR
        y: dial.cy - dial.coreR
        width: dial.coreR * 2
        height: width

        Rectangle {
            id: ping
            anchors.centerIn: parent
            width: parent.width
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Theme.accent
            opacity: 0
            ParallelAnimation {
                running: dial.visible && dial.online
                loops: Animation.Infinite
                onStopped: ping.opacity = 0
                NumberAnimation { target: ping; property: "scale"; from: 1; to: 2.6; duration: 2200; easing.type: Easing.OutCubic }
                NumberAnimation { target: ping; property: "opacity"; from: 0.7; to: 0; duration: 2200 }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.barBg
            border.width: 1.5
            border.color: dial.online ? Theme.accent : Theme.textMuted
        }
        Rectangle {
            anchors.centerIn: parent
            width: 8
            height: 8
            radius: 4
            color: dial.online ? Theme.accent : Theme.textMuted
        }
    }
    Rectangle {
        x: dial.cx - 76
        y: dial.cy + dial.coreR + 12
        width: 152
        height: coreCol.implicitHeight + 8
        radius: 3
        color: Qt.rgba(Theme.barBg.r, Theme.barBg.g, Theme.barBg.b, 0.75)

        Column {
            id: coreCol
            anchors.centerIn: parent
            width: parent.width - 8
            spacing: 2
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: dial.coreTitle
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 9
                font.letterSpacing: 2
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: dial.coreSub
                color: Theme.text
                font.family: "monospace"
                font.pixelSize: 11
            }
        }
    }

    //--- labels on the outer arc; the selected one is big and shows its detail line
    Repeater {
        model: dial.n

        delegate: Item {
            id: lab
            required property int index
            readonly property var it: dial.items[index]
            readonly property real rel: index - dial.pos
            readonly property real aDeg: Math.abs(rel) * dial.stepDeg
            readonly property real ang: rel * dial.stepRad
            readonly property real foc: Math.max(0, 1 - Math.abs(rel))
            readonly property real e: foc * foc * (3 - 2 * foc)
            readonly property bool isSel: index === dial.cur
            readonly property real vis: Math.max(0, Math.min(1, (dial.visDeg - aDeg) / 10))

            width: 240
            height: labCol.implicitHeight
            x: dial.cx + dial.labelR * Math.cos(ang)
            y: dial.cy + dial.labelR * Math.sin(ang) - height / 2 - (isSel ? dial.openT * 46 : 0)
            scale: 0.8 + 0.55 * e
            transformOrigin: Item.Left
            visible: vis > 0.01
            opacity: vis *(isSel ? 1 : (1 - dial.openT)) * (0.45 + 0.55 * e)
            z: isSel ? 2 : 1

            Column {
                id: labCol
                width: parent.width
                spacing: 1

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: lab.it ? lab.it.label : ""
                    color: lab.it ? (lab.it.kind === "active" ? Qt.lighter(Theme.accent, 1.5) : Theme.text) : Theme.text
                    font.family: "monospace"
                    font.pixelSize: 14
                    font.bold: lab.it ? lab.it.kind === "active" : false
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    opacity: lab.e
                    text: lab.it ? lab.it.sub : ""
                    color: Theme.textMuted
                    font.family: "monospace"
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: lab.visible && (lab.isSel || !dial.opened)
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (lab.isSel) dial.toggleOpen()
                    else dial.go(lab.index)
                }
            }
        }
    }

    //--- card area (children of DialView land here)
    Item {
        id: cardHost
        x: dial.cx + dial.labelR
        y: dial.cy + 2
        width: dial.width - x
        height: dial.height - y
        opacity: dial.openT
        visible: opacity > 0.01
        enabled: dial.opened
        transform: Translate { x: (1 - dial.openT) * 28 }
    }
}