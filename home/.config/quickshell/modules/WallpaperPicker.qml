import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

//--- WALLPAPER PICKER (the "Orrery") ---------------------------------------------------
//1st: Overlay skeleton only (tabs, counter, brackets, Esc / Tab)
//2nd: Wallpaper discs on and elliptical orbit, selected one locked in the center 
Scope {
    IpcHandler {
        target: "wallpaperpicker"
        function toggle(): void { WallpaperPickerBridge.toggle() }
        function close(): void { WallpaperPickerBridge.close() }
        function tab(name: string): void { WallpaperPickerBridge.openTab(name) }
    }

    PanelWindow {
        id: win
        readonly property bool open: WallpaperPickerBridge.open
        //stay mapped while the close fade plays
        visible: open || root.opacity > 0.01
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        function initPicker() {
            if (root.n > 0) {
                var idx = Math.max(0, WallpaperState.index)
                var k = Math.round((WallpaperPickerBridge.cursorRaw - idx) / root.n)
                WallpaperPickerBridge.cursorRaw = idx + k * root.n
                root.requestAll()
                root.syncTransition()
            }
            Qt.callLater(root.fixFocus)
        }

        //on open: start from the currently applied wallpaper (keeping the turn count so it doesn't spin back)
        onVisibleChanged: {
            if (visible && open) {
                initPicker()
            } else if (!visible) {
                root.pickMap = ({})
                filterInput.text = ""
            }
        }
        onOpenChanged: if (open && visible) initPicker()

        //scrim: the wallpaper stays faintly visible behind the UI
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.80)
            opacity: win.open ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }
        }

        Item {
            id: root
            anchors.fill: parent
            focus: win.open
            opacity: win.open ? 1 : 0
            scale: win.open ? 1 : 1.04             //settles in from slightly larger
            transformOrigin: Item.Center
            Behavior on opacity {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }

            readonly property var tabs: [
                { key: "orbit", label: "ORBIT" },
                { key: "transition", label: "TRANSITION" },
                { key: "palette", label: "PALETTE" },
                { key: "live", label: "LIVE" },
                { key: "settings", label: "SETTINGS" }
            ]
            readonly property bool onOrbit: WallpaperPickerBridge.tab === "orbit"
            readonly property int tabIdx: {
                for (var i = 0; i < tabs.length; i++)
                    if (tabs[i].key === WallpaperPickerBridge.tab) return i
                return 0
            }
            readonly property color rowSel: Qt.rgba(pAccent.r, pAccent.g, pAccent.b, 0.14)
            readonly property color rowClear: Qt.rgba(pAccent.r, pAccent.g, pAccent.b, 0)

            //--- ORBIT GEOMETRY (designed at 1920x1080, scaled by me)
            readonly property real u: Math.min(width / 1920, height / 1080)
            readonly property int n: WallpaperState.files.length
            readonly property real cx: width / 2
            readonly property real cy: height / 2 + 10 * u
            readonly property real rad: 120 * u                    //center disc radius
            readonly property real rx: 520 * u                     //orbit radii
            readonly property real ry: 245 * u
            property real pos: WallpaperPickerBridge.cursorRaw
            readonly property int cursor: WallpaperPickerBridge.mod(WallpaperPickerBridge.cursorRaw, n)
            Behavior on pos { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            readonly property string curPath: n > 0 ? WallpaperState.files[cursor] : ""
            readonly property bool onPalette: WallpaperPickerBridge.tab === "palette"
            property var pickMap: ({})                             //path -> accent index chosen in this session
            readonly property var base: WallpaperState.previews[curPath]
            readonly property var cands: base ? base.candidates : []
            readonly property int accIdx: typeof pickMap[curPath] === "number" ? pickMap[curPath] : (pickMap[curPath] !== undefined ? -1 : (base ? base.accentIndex : 0))
            readonly property string previewKey: pickMap[curPath] !== undefined ? curPath + "|" + pickMap[curPath] : curPath
            readonly property var prev: WallpaperState.previews[previewKey]
            readonly property var roleKeys: ["accent", "accent2", "bg", "surface", "field", "border", "hairline", "dim", "faint", "textMuted", "text",
                "hud", "hudHot", "hudText", "hudBg", "hudSel", "hudLine", "hudDeep", "hudWarn", "hudMute", "hudSub", "hudBody",
                "ink", "inkMuted", "pcbBg", "pcbTrace", "pcbPart", "pcbSocket", "pcbGlow", "lockScene", "lockGhost", "lockBeam"]
            property color pAccent: prev ? prev.roles.accent : Theme.accent
            property color pHud: prev ? prev.roles.hud : Theme.hud
            Behavior on pAccent { ColorAnimation { duration: 350 } }
            Behavior on pHud { ColorAnimation { duration: 350 } }
            readonly property var swatchKeys: ["accent", "accent2", "hud", "bg", "surface", "text"]
            readonly property string infoLine: {
                var m = WallpaperState.meta[curPath]
                var res = (m && m[0] > 0) ? m[0] + "x" + m[1] : "-"
                var typ = WallpaperState.isVideo(curPath) ? "LIVE" : "STILL"
                var ap = curPath === WallpaperState.current ? "   ● APPLIED" : ""
                return res + "   " + typ + ap
            }
            readonly property bool onSettings: WallpaperPickerBridge.tab === "settings"
            property int sSel: 0
            property bool editFolder: false
            readonly property var sItems: [
                { key: "folder", label: "WALLPAPER FOLDER", desc: "" },
                { key: "auto", label: "AUTO-ROTATE", desc: "Change the wallpaper on a timer. ← → picks the interval." },
                { key: "order", label: "ROTATE ORDER", desc: "Sequential or random order for auto-rotate." },
                { key: "sched", label: "DAY / NIGHT SCHEDULE", desc: "Switch between two wallpapers by time of day. Pauses auto-rotate." },
                { key: "day", label: "DAY WALLPAPER", desc: "Enter assigns the wallpaper that is applied right now." },
                { key: "night", label: "NIGHT WALLPAPER", desc: "Enter assigns the wallpaper that is applied right now." },
                { key: "dayStart", label: "DAY STARTS", desc: "← → changes it in 30 minute steps." },
                { key: "nightStart", label: "NIGHT STARTS", desc: "← → changes it in 30 minute steps." }
            ]
            readonly property var autoSteps: [0, 1, 5, 15, 30, 60, 180]
            property string query: ""
            readonly property var matches: {
                var q = query.trim().toLowerCase()
                var out = []
                if (q === "") return out
                for (var i = 0; i < n; i++) {
                    if (WallpaperState.nameOf(WallpaperState.files[i]).toLowerCase().indexOf(q) >= 0) out.push(i)
                }
                return out
            }

            function gotoIndex(i) { move(wrapRel(i - cursor)) }

            function jumpFirst() {
                if (matches.length === 0) return
                var best = matches[0]
                for (var k = 1; k < matches.length; k++) {
                    if (Math.abs(wrapRel(matches[k] - cursor)) < Math.abs(wrapRel(best - cursor))) best = matches[k]
                }
                gotoIndex(best)
            }

            function cycleMatch(dir) {
                if (matches.length === 0) return
                var target = -1
                if (dir > 0) {
                    for (var a = 0; a < matches.length; a++) if (matches[a] > cursor)
                    if (target < 0) target = matches[0]
                } else {
                    for (var b = matches.length - 1; b >= 0; b--) if (matches[b] < cursor) { target = matches[b]; break }
                    if (target < 0) target = matches[matches.length - 1]
                }
                gotoIndex(target)
            }

            //the filter line owns the keyboard on the ORBIT tab, every other tab uses the root item
            function fixFocus() {
                if (onOrbit && win.visible) filterInput.forceActiveFocus()
                else root.forceActiveFocus()
            }

            function fmtTime(m) { return pad(Math.floor(m / 60)) + ":" + pad(m % 60) }

            function settingsValue(key) {
                if (key === "auto") {
                    var a = WallpaperState.autoMin
                    return a === 0 ? "OFF" : (a >= 60 ? (a / 60) + " H" : a + " MIN")
                }
                if (key === "order") return WallpaperState.autoRandom ? "RANDOM" : "SEQUENTIAL"
                if (key === "sched") return WallpaperState.schedOn ? "ON" : "OFF"
                if (key === "day") return WallpaperState.dayWall !== "" ? WallpaperState.nameOf(WallpaperState.dayWall) : "NOT SET"
                if (key === "night") return WallpaperState.nightWall !== "" ? WallpaperState.nameOf(WallpaperState.nightWall) : "NOT SET"
                if (key === "dayStart") return fmtTime(WallpaperState.dayStart)
                if (key === "nightStart") return fmtTime(WallpaperState.nightStart)
                return ""
            }

            function settingsAdjust(d) {
                var k = sItems[sSel].key
                if (k === "auto") {
                    var i = autoSteps.indexOf(WallpaperState.autoMin)
                    if (i < 0) i = 0
                    WallpaperState.setAutoMin(autoSteps[Math.max(0, Math.min(autoSteps.length - 1, i + d))])
                } else if (k === "order") {
                    WallpaperState.setAutoRandom(!WallpaperState.autoRandom)
                } else if (k === "sched") {
                    WallpaperState.setSchedOn(!WallpaperState.schedOn)
                } else if (k === "dayStart") {
                    WallpaperState.setDayStart((WallpaperState.dayStart + d * 30 + 1440) % 1440)
                } else if (k === "nightStart") {
                    WallpaperState.setNightStart((WallpaperState.nightStart + d * 30 + 1440) % 1440)
                }
            }

            function settingsEnter() {
                var k = sItems[sSel].key
                if (k === "folder") {
                    editFolder = true
                    folderInput.text = WallpaperState.folder
                    folderInput.forceActiveFocus()
                } else if (k === "auto") {
                    var i = autoSteps.indexOf(WallpaperState.autoMin)
                    WallpaperState.setAutoMin(autoSteps[(i + 1) % autoSteps.length])
                } else if (k === "day") {
                    WallpaperState.setDayWall(WallpaperState.current)
                } else if (k === "night") {
                    WallpaperState.setNightWall(WallpaperState.current)
                } else {
                    settingsAdjust(1)
                }
            }

            function commitFolder() {
                WallpaperState.setFolder(folderInput.text.trim())
                editFolder = false
                root.forceActiveFocus()
            }

            function horiz(d) {
                if (onOrbit || onPalette) move(d)
                else if (onSettings) settingsAdjust(d)
            }

            function requestAll() {
                for (var i = 0; i < n; i++) WallpaperState.wantPreview(WallpaperState.files[(cursor + i) % n], false)
            }

            function pickAccent(i) {
                if (i < 0 || i >= cands.length) return
                var m = Object.assign({}, pickMap)
                m[curPath] = i
                pickMap = m
                WallpaperState.wantPreview(curPath, true, i)
            }

            function hsl2rgb(h, s, l) {
                var c = (1 - Math.abs(2 * l - 1)) * s
                var x = c * (1 - Math.abs((h * 6) % 2 - 1))
                var m = l - c / 2
                var r = 0, g = 0, b = 0
                var k = Math.floor(h * 6) % 6
                if ( k === 0) { r = c; g = x }
                else if (k === 1) { r = x; g = c }
                else if (k === 2) { g = c; b = x }
                else if (k === 3) { g = x; b = c }
                else if (k === 4) { r = x; b = c }
                else { r = c; b = x }
                return [Math.round((r + m) * 255), Math.round((g + m) * 255), Math.round((b + m) * 255)]
            }

            function hex2(v) { return (v < 16 ? "0" : "") + v.toString(16) }

            function hslHex(h, s, l) {
                var c = hsl2rgb(h, s, l)
                return "#" + hex2(c[0]) + hex2(c[1]) + hex2(c[2])
            }

            function rgbToHsl(hex) {
                var r = parseInt(hex.substring(1, 3), 16) / 255
                var g = parseInt(hex.substring(3, 5), 16) / 255
                var b = parseInt(hex.substring(5, 7), 16) / 255
                var mx = Math.max(r, g, b), mn = Math.min(r, g, b)
                var l = (mx + mn) / 2
                var d = mx - mn
                var h = 0, s = 0
                if (d > 0) {
                    s = d / (1 - Math.abs(2 * l - 1))
                    if (mx === r) h = ((g - b) / d) % 6
                    else if (mx === g) h = (b - r) / d + 2
                    else h = (r - g) / d + 4
                    h = ((h / 6) + 1) % 1
                }
                return [h, s, l]
            }

            function pickCustom(hex) {
                var m = Object.assign({}, pickMap)
                m[curPath] = hex
                pickMap = m
                WallpaperState.wantPreview(curPath, true, hex)
            }

            function prefetchAccents() {
                for (var i = 0; i < cands.length; i++) WallpaperState.wantPreview(curPath, false, i)
            }

            onBaseChanged: if (onPalette) prefetchAccents()

            Connections {
                target: WallpaperPickerBridge
                function onTabChanged() {
                    if (WallpaperPickerBridge.tab === "palette") root.prefetchAccents()
                    if (WallpaperPickerBridge.tab === "transition") root.syncTransition()
                    Qt.callLater(root.fixFocus)
                }
            }

            Shortcut { sequence: "1"; enabled: root.onPalette && win.visible; onActivated: root.pickAccent(0) }
            Shortcut { sequence: "2"; enabled: root.onPalette && win.visible; onActivated: root.pickAccent(1) }
            Shortcut { sequence: "3"; enabled: root.onPalette && win.visible; onActivated: root.pickAccent(2) }
            Shortcut { sequence: "4"; enabled: root.onPalette && win.visible; onActivated: root.pickAccent(3) }

            onCurPathChanged: if (curPath !== "") WallpaperState.wantPreview(curPath, true)

            readonly property bool onTrans: WallpaperPickerBridge.tab === "transition"
            readonly property var tList: [
                { key: "fade", label: "FADE", desc: "Smooth crossfade between the two wallpapers.", mode: 0 },
                { key: "radar", label: "RADAR", desc: "A sweeping beam reveals the new wallpaper.", mode: 1 },
                { key: "iris", label: "IRIS", desc: "Opens from the center with a glowing ring.", mode: 2 },
                { key: "raster", label: "RASTER", desc: "A scan line draws the new image top to bottom.", mode: 3 },
                { key: "glitch", label: "GLITCH", desc: "Slices tear and split into color channels.", mode: 4 },
                { key: "sketch", label: "SKETCH-IN", desc: "Outlines are drawn first, then the color floods in.", mode: 5 },
                { key: "summon", label: "SUMMON", desc: "A rune circle is drawn, then the wallpaper bursts out of it.", mode: 6 },
                { key: "constellation", label: "CONSTELLATION", desc: "Stars light up and connect, then the image resolves.", mode: 7 },
                { key: "decode", label: "DECODE", desc: "The wallpaper turns into code, then resolves into the new one.", mode: 8 },
                { key: "random", label: "RANDOM", desc: "A different effect every time.", mode: -1 }
            ]
            readonly property var modeMs: [600, 1500, 1200, 1300, 950, 3200, 2600, 2800, 2800]
            readonly property var shaderFiles: ["trans", "trans", "trans", "trans", "trans", "sketch", "summon", "constel", "decode"]
            property int tSel: 0
            property int pvMode: 0
            property bool pvFlip: false
            readonly property int pvMs: modeMs[pvMode]
            readonly property string nextPath: n > 1 ? WallpaperState.files[(cursor + 1) % n] : curPath
            readonly property bool onLive: WallpaperPickerBridge.tab === "live"
            property int lSel: 0
            readonly property var lItems: [
                { key: "play", label: "PLAYBACK", desc: "Pause or resume the live wallpaper by hand." },
                { key: "battery", label: "PAUSE ON BATTERY", desc: "Stop playing while the laptop runs on battery." },
                { key: "fullscreen", label: "PAUSE ON FULLSCREEN", desc: "Stop playing while a fullscreen window is focused." }
            ]
            readonly property var liveFiles: WallpaperState.files.filter(function(f) { return WallpaperState.isVideo(f) })

            function liveValue(key) {
                if (key === "play") return WallpaperState.livePaused ? "PAUSED" : "PLAYING"
                if (key === "battery") return WallpaperState.pauseOnBattery ? "ON" : "OFF"
                return WallpaperState.pauseOnFullscreen ? "ON" : "OFF"
            }

            function liveToggle() {
                var k = lItems[lSel].key
                if (k === "play") WallpaperState.setLivePaused(!WallpaperState.livePaused)
                else if (k === "battery") WallpaperState.setPauseOnBattery(!WallpaperState.pauseOnBattery)
                else WallpaperState.setPauseOnFullscreen(!WallpaperState.pauseOnFullscreen)
            }

            function moveSel(d) {
                if (onTrans) tSel = Math.max(0, Math.min(tList.length - 1, tSel + d))
                else if (onLive) lSel = Math.max(0, Math.min(lItems.length - 1, lSel + d))
                else if (onSettings) sSel = Math.max(0, Math.min(sItems.length - 1, sSel + d))
            }

            function syncTransition() {
                for (var i = 0; i < tList.length; i++) if (tList[i].key === WallpaperState.transition) tSel = i
                pvPick()
            }

            function chooseTransition() { WallpaperState.setTransition(tList[tSel].key) }

            function pvPick() {
                var t = tList[tSel]
                pvMode = t.mode >= 0 ? t.mode : 1 + Math.floor(Math.random() * 8)
            }

            function enterKey() {
                if (onTrans) chooseTransition()
                else if (onLive) liveToggle()
                else if (onSettings) settingsEnter()
                else if (onOrbit || onPalette) applySelected()
            }

            onTSelChanged: pvPick()

            function pad(n) { return (n < 10 ? "0" : "") + n }

            function toUrl(p) {
                return p === "" ? "" : "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F")
            }

            function nextTab() {
                var i = 0
                for (var k = 0; k < tabs.length; k++) if (tabs[k].key === WallpaperPickerBridge.tab) i = k
                WallpaperPickerBridge.tab = tabs[(i + 1) % tabs.length].key
            }

            //distance from the center slot, wrapped into (-n/2, n/2)
            function wrapRel(d) {
                var m = WallpaperPickerBridge.mod(d, n)
                return m > n / 2 ? m - n : m
            }

            //position / size / opacity of a disc that is `rel` slots away from the selected one
            function slot(rel) {
                var a = (90 + rel * 360 / n) * Math.PI / 180
                var depth = (1 + Math.sin(a)) / 2               //0 = back of the ring, 1 = front
                var os = 0.30 + 0.16 * depth
                var w = Math.max(0, 1 - Math.abs(rel))
                var e = w * w * ( 3 - 2 * w)                    //0 on the ring ... 1 in the center
                return {
                    x: rx * Math.cos(a) * (1 - e),
                    y: ry * Math.sin(a) * (1 - e),
                    s: os + (1 - os) * e,
                    o: (0.55 + 0.45 * depth) * (1 - e) + e
                }
            }

            function move(d) { WallpaperPickerBridge.cursorRaw += d }

            function applySelected() {
                if (n === 0) return
                WallpaperState.set(WallpaperState.files[cursor], pickMap[WallpaperState.files[cursor]])
                WallpaperPickerBridge.close()
            }

            Keys.onEscapePressed: WallpaperPickerBridge.close()
            Keys.onTabPressed: root.nextTab()
            Keys.onLeftPressed: root.horiz(-1)
            Keys.onRightPressed: root.horiz(1)
            Keys.onUpPressed: root.moveSel(-1)
            Keys.onDownPressed: root.moveSel(1)
            Keys.onReturnPressed: root.enterKey()
            Keys.onEnterPressed: root.enterKey()

            //frame: hairline border + accent corner brackets
            Rectangle {
                anchors.fill: parent
                anchors.margins: 20
                color: "transparent"
                border.color: Theme.hairline
                border.width: 1
            }
            CornerBrackets {
                anchors.fill: parent
                anchors.margins: 20
                bracketColor: root.pAccent
                shadowColor: "transparent"
            }

            //--- ORBIT VIEW ----------------------------------------------
            SlideView {
                id: orbit
                anchors.fill: parent
                active: root.onOrbit
                dir: root.tabIdx > 0 ? -1 : 1

                //orbit ellipses
                Shape {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.samples: 4

                    ShapePath {
                        strokeColor: Theme.hairline
                        strokeWidth: 1
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: root.cx; centerY: root.cy
                            radiusX: root.rx; radiusY: root.ry
                            startAngle: 0; sweepAngle: 360
                        }
                    }
                    ShapePath {
                        strokeColor: Theme.hairline
                        strokeWidth: 1
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: root.cx; centerY: root.cy
                            radiusX: root.rx * 0.66; radiusY: root.ry * 0.66
                            startAngle: 0; sweepAngle: 360
                        }
                    }
                }

                //summoning ring 1: dashed, turns slowly
                Shape {
                    id: ringA
                    readonly property real rr: root.rad + 48 * root.u
                    x: root.cx - rr - 2
                    y: root.cy - rr - 2
                    width: rr * 2 + 4
                    height: rr * 2 + 4
                    layer.enabled: true
                    layer.samples: 4
                    NumberAnimation on rotation { from: 0; to: 360; duration: 70000; loops: Animation.Infinite; running: win.visible }

                    ShapePath {
                        strokeColor: root.pHud
                        strokeWidth: 1
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [14, 8]
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: ringA.width / 2; centerY: ringA.height / 2
                            radiusX: ringA.rr; radiusY: ringA.rr
                            startAngle: 0; sweepAngle: 360
                        }
                    }
                }

                //summoning ring 2: dotted, turns the other way
                Shape {
                    id: ringB
                    readonly property real rr: root.rad + 28 * root.u
                    x: root.cx - rr - 2
                    y: root.cy - rr - 2
                    width: rr * 2 + 4
                    height: rr * 2 + 4
                    layer.enabled: true
                    layer.samples: 4
                    NumberAnimation on rotation { from: 360; to: 0; duration: 45000; loops: Animation.Infinite; running: win.visible }

                    ShapePath {
                        strokeColor: root.pAccent
                        strokeWidth: 2
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [0.6, 7]
                        capStyle: ShapePath.RoundCap
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: ringB.width / 2; centerY: ringB.height / 2
                            radiusX: ringB.rr; radiusY: ringB.rr
                            startAngle: 0; sweepAngle: 360
                        }
                    }
                }

                //lock ring around the selected disc
                Rectangle {
                    width: (root.rad + 10 * root.u) * 2
                    height: width
                    x: root.cx - width / 2
                    y: root.cy - height / 2
                    radius: width / 2
                    color: "transparent"
                    border.color: root.pAccent
                    border.width: 1.5
                }

                //wallpaper discs
                Repeater {
                    model: WallpaperState.files

                    delegate: Item {
                        id: d
                        required property int index
                        required property string modelData
                        readonly property real rel: root.wrapRel(index - root.pos)
                        readonly property var sl: root.slot(rel)
                        readonly property bool selected: Math.abs(rel) < 0.5

                        width: root.rad * 2
                        height: root.rad * 2
                        x: root.cx - width / 2 + sl.x
                        y: root.cy - height / 2 + sl.y
                        scale: sl.s
                        opacity: sl.o
                        z: Math.round(sl.s * 100)

                        Item {
                            id: pic
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: maskItem
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }

                            Image {
                                anchors.fill: parent
                                source: root.toUrl(WallpaperState.stillOf(d.modelData))
                                fillMode: Image.PreserveAspectCrop
                                sourceSize.height: 512
                                asynchronous: true
                                mipmap: true
                            }
                        }

                        Item {
                            id: maskItem
                            visible: false
                            layer.enabled: true
                            width: d.width
                            height: d.height
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "black"
                            }
                        }

                        //rim
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: 3
                            border.color: d.selected ? root.pAccent : Theme.border
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (d.selected) root.applySelected()
                                else root.move(Math.round(d.rel))
                            }
                        }
                    }
                }

                //targeting brackets around the selected disc
                CornerBrackets {
                    readonly property real half: root.rad + 78 * root.u
                    x: root.cx - half
                    y: root.cy - half
                    width: half * 2
                    height: half * 2
                    z: 200
                    bracketColor: root.pAccent
                    shadowColor: "transparent"
                    arm: 22 * root.u
                    thickness: 2
                }
            }

            //--- PALETTE VIEW: choose the accent of the highlighted wallpaper
            SlideView {
                id: paletteView
                anchors.fill: parent
                active: root.onPalette
                dir: root.tabIdx > 2 ? -1 : 1

                Rectangle {
                    id: thumbBox
                    x: 60 * root.u
                    y: 150 * root.u
                    width: 560 * root.u
                    height: 315 * root.u
                    color: Theme.field
                    border.color: root.pAccent
                    border.width: 2

                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: root.toUrl(WallpaperState.stillOf(root.curPath))
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.height: 540
                        asynchronous: true
                        mipmap: true
                    }
                }
                Text {
                    x: thumbBox.x
                    y: thumbBox.y + thumbBox.height + 14
                    width: thumbBox.width
                    elide: Text.ElideRight
                    text: WallpaperState.nameOf(root.curPath).toUpperCase()
                    color: Theme.text
                    font.family: "monospace"
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }
                Text {
                    x: thumbBox.x
                    y: thumbBox.y + thumbBox.height + 40
                    text: root.infoLine
                    color: Theme.dim
                    font.family: "monospace"
                    font.pixelSize: 12
                }

                Column {
                    x: 700 * root.u
                    y: 150 * root.u
                    spacing: 18

                    Text {
                        text: "ACCENT   (KEYS 1-4)"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Row {
                        spacing: 16
                        Repeater {
                            model: root.cands
                            delegate: Rectangle {
                                id: chip
                                required property int index
                                required property string modelData
                                readonly property bool sel: index === root.accIdx
                                width: 92 * root.u
                                height: width
                                color: modelData
                                border.width: sel ? 3 : 1
                                border.color: sel ? Theme.text : Theme.border

                                Text {
                                    anchors.centerIn: parent
                                    text: chip.index + 1
                                    color: Theme.bg
                                    font.family: "monospace"
                                    font.pixelSize: 22
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.pickAccent(chip.index)
                                }
                            }
                        }
                    }
                    Text {
                        visible: root.cands.length === 1
                        text: "THIS IMAGE HAS ONE DOMINANT HUE"
                        color: Theme.faint
                        font.family: "monospace"
                        font.pixelSize: 11
                        font.letterSpacing: 1
                    }
                    Text {
                        topPadding: 10
                        text: "PALETTE"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Flow {
                        width: 780 * root.u
                        spacing: 10

                        Repeater {
                            model: root.roleKeys
                            delegate: Column {
                                id: tile
                                required property string modelData
                                spacing: 4

                                Rectangle {
                                    width: 78 * root.u
                                    height: 36 * root.u
                                    color: root.prev ? root.prev.roles[tile.modelData] : Theme.surface
                                    border.color: Theme.border
                                    border.width: 1
                                }
                                Text {
                                    text: tile.modelData
                                    color: Theme.faint
                                    font.family: "monospace"
                                    font.pixelSize: 9
                                }
                            }
                        }
                    }
                    Text {
                        topPadding: 6
                        text: root.prev ? "BAR FOREGROUND   TOP " + root.prev.barFg.top.toUpperCase() + "   BOTTOM " + root.prev.barFg.bottom.toUpperCase() : ""
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 11
                        font.letterSpacing: 1
                    }
                }

                //custom accent: color wheel (hue = angle, saturation = distance) + lightness slider
                Item {
                    id: wheelBox
                    x: 1520 * root.u
                    y: 150 * root.u
                    width: Math.round(260 * root.u)
                    height: width + 110

                    property real wH: 0.6
                    property real wS: 0.7
                    property real wL: 0.6
                    property bool dragging: false
                    readonly property string hex: root.hslHex(wH, wS, wL)

                    //follow the previewed accent while not dragging
                    Connections {
                        target: root
                        function onPrevChanged() {
                            if (wheelBox.dragging || !root.prev) return
                            var c = root.rgbToHsl(root.prev.roles.accent)
                            wheelBox.wH = c[0]
                            wheelBox.wS = c[1]
                            wheelBox.wL = Math.max(0.40, Math.min(0.75, c[2]))
                        }
                    }

                    Text {
                        y: -26
                        text: "CUSTOM ACCENT"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }

                    ShaderEffect {
                        id: wheel
                        width: wheelBox.width
                        height: wheelBox.width
                        property real lightness: wheelBox.wL
                        fragmentShader: Qt.resolvedUrl("shaders/wheel.frag.qsb")
                    }

                    //marker
                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        x: wheel.width / 2 + Math.cos(wheelBox.wH * 2 * Math.PI) * wheelBox.wS * wheel.width / 2 - 8
                        y: wheel.height / 2 + Math.sin(wheelBox.wH * 2 * Math.PI) * wheelBox.wS * wheel.height / 2 - 8
                        color: wheelBox.hex
                        border.color: Theme.text
                        border.width: 2
                    }

                    MouseArea {
                        anchors.fill: wheel
                        cursorShape: Qt.CrossCursor
                        function setFrom(mx, my) {
                            var r0 = width / 2
                            var dx = mx - r0
                            var dy = my - r0
                            wheelBox.wH = (Math.atan2(dy, dx) / (2 * Math.PI) + 1) % 1
                            wheelBox.wS = Math.min(1, Math.sqrt(dx * dx + dy * dy) / r0)
                        }
                        onPressed: (m) => { wheelBox.dragging = true; setFrom(m.x, m.y) }
                        onPositionChanged: (m) => { if (pressed) setFrom(m.x, m.y) }
                        onReleased: {
                            wheelBox.dragging = false
                            root.pickCustom(wheelBox.hex)
                        }
                    }

                    //lightness slider
                    Rectangle {
                        id: lSlider
                        y: wheel.height + 26
                        width: wheel.width
                        height: 14
                        color: Theme.field
                        border.color: Theme.border
                        border.width: 1

                        Rectangle {
                            width: parent.width * (wheelBox.wL - 0.40) / 0.35
                            height: parent.height
                            color: wheelBox.hex
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function setL(mx) { wheelBox.wL = 0.40 + 0.35 * Math.max(0, Math.min(1, mx / width)) }
                            onPressed: (m) => { wheelBox.dragging = true; setL(m.x) }
                            onPositionChanged: (m) => { if (pressed) setL(m.x) }
                            onReleased: {
                                wheelBox.dragging = false
                                root.pickCustom(wheelBox.hex)
                            }
                        }
                    }
                    Text {
                        y: wheel.height + 50
                        text: "LIGHTNESS      " + wheelBox.hex.toUpperCase()
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 11
                        font.letterSpacing: 1
                    }
                }
            }

            //--- TRANSITION VIEW: choose the wallpaper transition, with a looping live preview
            SlideView {
                id: transView
                anchors.fill: parent
                active: root.onTrans
                dir: root.tabIdx > 1 ? -1 : 1

                Rectangle {
                    id: pvBox
                    x: 60 * root.u
                    y: 150 * root.u
                    width: 720 * root.u
                    height: 405 * root.u
                    color: Theme.field
                    border.color: root.pAccent
                    border.width: 2
                    clip: true

                    Image {
                        id: pvA
                        anchors.fill: parent
                        anchors.margins: 2
                        source: root.toUrl(WallpaperState.stillOf(root.curPath))
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.height: 480
                        asynchronous: true
                        layer.enabled: true
                    }
                    Image {
                        id: pvB
                        anchors.fill: parent
                        anchors.margins: 2
                        source: root.toUrl(WallpaperState.stillOf(root.nextPath))
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.height: 480
                        asynchronous: true
                        layer.enabled: true
                    }
                    Image {
                        id: pvGlyph
                        source: Qt.resolvedUrl("shaders/glyphs.png")
                        x: 0
                        y: 0
                        width: 4
                        height: 4
                        smooth: true
                    }
                    ShaderEffect {
                        id: pvFx
                        anchors.fill: parent
                        anchors.margins: 2
                        property variant oldTex: root.pvFlip ? pvB : pvA
                        property variant newTex: root.pvFlip ? pvA : pvB
                        property real progress: 0
                        property real aspect: width / Math.max(1, height)
                        property int mode: root.pvMode
                        property color accent: root.pAccent
                        property size texel: Qt.size(1 / Math.max(1, width), 1 / Math.max(1, height))
                        property variant glyphTex: pvGlyph
                        fragmentShader: Qt.resolvedUrl("shaders/" + root.shaderFiles[root.pvMode] + ".frag.qsb")
                    }
                }

                SequentialAnimation {
                    running: root.onTrans && win.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: 600 }
                    NumberAnimation { target: pvFx; property: "progress"; from: 0; to: 1; duration: root.pvMs; easing.type: root.pvMode >= 5 ? Easing.Linear : Easing.InOutSine }
                    PauseAnimation { duration: 800 }
                    ScriptAction { script: { root.pvFlip = !root.pvFlip; pvFx.progress = 0; root.pvPick() } }
                }

                Text {
                    x: pvBox.x
                    y: pvBox.y + pvBox.height + 14
                    text: "PREVIEW   " + root.tList[root.tSel].label + "   " + (root.pvMs / 1000).toFixed(1) + " S"
                    color: Theme.dim
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.letterSpacing: 2
                }
                Text {
                    x: pvBox.x
                    y: pvBox.y + pvBox.height + 40
                    visible: root.n < 2
                    text: "NEEDS AT LEAST TWO WALLPAPERS"
                    color: Theme.faint
                    font.family: "monospace"
                    font.pixelSize: 11
                }

                Column {
                    x: 860 * root.u
                    y: 150 * root.u
                    spacing: 10

                    Text {
                        text: "TRANSITION   (ENTER = USE)"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Repeater {
                        model: root.tList

                        delegate: Rectangle {
                            id: trow
                            required property int index
                            required property var modelData
                            readonly property bool sel: index === root.tSel
                            readonly property bool cur: modelData.key === WallpaperState.transition
                            width: 780 * root.u
                            height: 74 * root.u
                            color: sel ? root.rowSel : root.rowClear
                            border.color: sel ? root.pAccent : Theme.hairline
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: Theme.durFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

                            Rectangle {
                                visible: trow.sel
                                width: 3
                                height: parent.height
                                color: root.pAccent
                            }
                            Column {
                                x: 24
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Text {
                                    text: trow.modelData.label
                                    color: trow.sel ? Theme.text : Theme.dim
                                    font.family: "monospace"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    font.letterSpacing: 3
                                }
                                Text {
                                    text: trow.modelData.desc
                                    color: Theme.faint
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 22
                                anchors.verticalCenter: parent.verticalCenter
                                visible: trow.cur
                                text: "● IN USE"
                                color: root.pAccent
                                font.family: "monospace"
                                font.pixelSize: 11
                                font.letterSpacing: 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.tSel = trow.index
                                    root.chooseTransition()
                                }
                            }
                        }
                    }
                }
            }

            //--- LIVE VIEW: live wallpaper status and rules
            SlideView {
                id: liveView
                anchors.fill: parent
                active: root.onLive
                dir: root.tabIdx > 3 ? -1 : 1

                Column {
                    x: 60 * root.u
                    y: 150 * root.u
                    spacing: 12

                    Text {
                        text: "LIVE WALLPAPER"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Text {
                        text: "● " + WallpaperState.liveStatus
                        color: WallpaperState.liveStatus === "PLAYING" ? root.pAccent : Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 22
                        font.weight: Font.Bold
                        font.letterSpacing: 3
                    }
                    Text {
                        text: WallpaperState.isVideo(WallpaperState.current) ? WallpaperState.nameOf(WallpaperState.current).toUpperCase() : "THE CURRENT WALLPAPER IS NOT A VIDEO"
                        color: Theme.faint
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Item { width: 1; height: 18 }

                    Repeater {
                        model: root.lItems

                        delegate: Rectangle {
                            id: lrow
                            required property int index
                            required property var modelData
                            readonly property bool sel: index === root.lSel
                            width: 780 * root.u
                            height: 74 * root.u
                            color: sel ? root.rowSel : root.rowClear
                            border.color: sel ? root.pAccent : Theme.hairline
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: Theme.durFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

                            Rectangle {
                                visible: lrow.sel
                                width: 3
                                height: parent.height
                                color: root.pAccent
                            }
                            Column {
                                x: 24
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Text {
                                    text: lrow.modelData.label
                                    color: lrow.sel ? Theme.text : Theme.dim
                                    font.family: "monospace"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    font.letterSpacing: 3
                                }
                                Text {
                                    text: lrow.modelData.desc
                                    color: Theme.faint
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 22
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.liveValue(lrow.modelData.key)
                                color: root.pAccent
                                font.family: "monospace"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.letterSpacing: 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.lSel = lrow.index
                                    root.liveToggle()
                                }
                            }
                        }
                    }

                    Item { width: 1; height: 14 }
                    Text {
                        text: "LIVE WALLPAPER IN THE LIBRARY   " + root.liveFiles.length
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Text {
                        text: root.liveFiles.length > 0 ? root.liveFiles.map(function(f) { return WallpaperState.nameOf(f) }).join("\n") : "NONE - ADD .MP4 / .WEBM / .MKV /.MOV FILES TO THE WALLPAPER FOLDER"
                        color: Theme.faint
                        font.family: "monospace"
                        font.pixelSize: 11
                        lineHeight: 1.4
                    }
                }
            }

            //--- SETTINGS VIEW: folder, auto-rotate, day / night schedule
            SlideView {
                id: settingsView
                anchors.fill: parent
                active: root.onSettings
                dir: 1

                Column {
                    x: 60 * root.u
                    y: 140 * root.u
                    spacing: 10

                    Text {
                        text: "SETTINGS   (↑ ↓ SELECT   ← → CHANGE   ENTER = TOGGLE / SET)"
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }

                    Rectangle {
                        id: folderRow
                        readonly property bool sel: root.sSel === 0
                        width: 900 * root.u
                        height: 66 * root.u
                        color: sel ? root.rowSel : root.rowClear
                        border.color: sel ? root.pAccent : Theme.hairline
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

                        Rectangle {
                            visible: folderRow.sel
                            width: 3
                            height: parent.height
                            color: root.pAccent
                        }
                        Column {
                            x: 24
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Text {
                                text: root.sItems[0].label
                                color: folderRow.sel ? Theme.text : Theme.dim
                                font.family: "monospace"
                                font.pixelSize: 15
                                font.weight: Font.Bold
                                font.letterSpacing: 3
                            }
                            Text {
                                visible: !root.editFolder
                                width: 820 * root.u
                                elide: Text.ElideMiddle
                                text: WallpaperState.folder
                                color: Theme.faint
                                font.family: "monospace"
                                font.pixelSize: 11
                            }
                            TextInput {
                                id: folderInput
                                visible: root.editFolder
                                width: 820 * root.u
                                color: Theme.text
                                selectionColor: root.pAccent
                                selectedTextColor: Theme.bg
                                font.family: "monospace"
                                font.pixelSize: 12
                                clip: true
                                selectByMouse: true
                                Keys.onReturnPressed: root.commitFolder()
                                Keys.onEnterPressed: root.commitFolder()
                                Keys.onEscapePressed: (event) => { root.editFolder = false; root.forceActiveFocus(); event.accepted = true }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.editFolder
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.sSel = 0
                                root.settingsEnter()
                            }
                        }
                    }

                    Repeater {
                        model: root.sItems.slice(1)

                        delegate: Rectangle {
                            id: srow
                            required property int index
                            required property var modelData
                            readonly property int real: index + 1
                            readonly property bool sel: real === root.sSel
                            width: 900 * root.u
                            height: 66 * root.u
                            color: sel ? root.rowSel : root.rowClear
                            border.color: sel ? root.pAccent : Theme.hairline
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: Theme.durFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

                            Rectangle {
                                visible: srow.sel
                                width: 3
                                height: parent.height
                                color: root.pAccent
                            }
                            Column {
                                x: 24
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    text: srow.modelData.label
                                    color: srow.sel ? Theme.text : Theme.dim
                                    font.family: "monospace"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    font.letterSpacing: 3
                                }
                                Text {
                                    text: srow.modelData.desc
                                    color: Theme.faint
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 22
                                anchors.verticalCenter: parent.verticalCenter
                                width: 300 * root.u
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideMiddle
                                text: root.settingsValue(srow.modelData.key)
                                color: root.pAccent
                                font.family: "monospace"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.letterSpacing: 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.sSel = srow.real
                                    root.settingsEnter()
                                }
                            }
                        }
                    }
                }
            }

            //--- FILTER LINE: type to jump to a wallpaper by name
            Rectangle {
                id: filterBar
                opacity: root.onOrbit ? 1 : 0
                visible: root.onOrbit || opacity > 0.01
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
                width: 460 * root.u
                height: 32
                x: (root.width - width) / 2
                y: root.height - 100
                color: Qt.rgba(Theme.field.r, Theme.field.g, Theme.field.b, 0.85)
                border.color: Theme.hairline
                border.width: 1

                Rectangle {
                    width: 3
                    height: parent.height
                    color: root.pAccent
                }
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: ">"
                    color: root.pAccent
                    font.family: "monospace"
                    font.pixelSize: 13
                }
                Text {
                    x: 32
                    anchors.verticalCenter: parent.verticalCenter
                    visible: filterInput.text === ""
                    text: "type to find"
                    color: Theme.faint
                    font.family: "monospace"
                    font.pixelSize: 12
                }
                TextInput {
                    id: filterInput
                    anchors.fill: parent
                    anchors.leftMargin: 32
                    anchors.rightMargin: 100
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    selectionColor: root.pAccent
                    selectedTextColor: Theme.bg
                    font.family: "monospace"
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true

                    onTextChanged: {
                        root.query = text
                        if (text.trim() !== "") root.jumpFirst()
                    }
                    Keys.onLeftPressed: root.move(-1)
                    Keys.onRightPressed: root.move(1)
                    Keys.onUpPressed: root.cycleMatch(-1)
                    Keys.onDownPressed: root.cycleMatch(1)
                    Keys.onReturnPressed: root.applySelected()
                    Keys.onEnterPressed: root.applySelected()
                    Keys.onTabPressed: root.nextTab()
                    Keys.onEscapePressed: {
                        if (text !== "") text = ""
                        else WallpaperPickerBridge.close()
                    }
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.query.trim() !== ""
                    text: root.matches.length + (root.matches.length === 1 ? " MATCH" : " MATCHES")
                    color: root.matches.length > 0 ? root.pAccent : Theme.faint
                    font.family: "monospace"
                    font.pixelSize: 11
                    font.letterSpacing: 1
                }
            }

            //--- READOUT: details of the highlighted wallpaper + its palette preview
            Rectangle {
                id: readout
                opacity: root.onOrbit ? 1 : 0
                visible: root.onOrbit || opacity > 0.01
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
                x: 48
                y: root.height - 80 - height
                width: 340
                height: 120
                color: Qt.rgba(Theme.field.r, Theme.field.g, Theme.field.b, 0.85)
                border.color: Theme.hairline
                border.width: 1

                Rectangle {
                    width: 3
                    height: parent.height
                    color: root.pAccent
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    anchors.leftMargin: 22
                    spacing: 8

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: WallpaperState.nameOf(root.curPath).toUpperCase()
                        color: Theme.text
                        font.family: "monospace"
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }
                    Text {
                        text: root.infoLine
                        color: Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Row {
                        spacing: 8
                        Repeater {
                            model: root.swatchKeys
                            delegate: Rectangle {
                                required property string modelData
                                width: 28
                                height: 18
                                color: root.prev ? root.prev.roles[modelData] : Theme.surface
                                border.color: Theme.border
                                border.width: 1
                            }
                        }
                    }
                    Text {
                        text: root.prev ? (root.prev.custom ? "CUSTOM ACCENT " + root.prev.custom.toUpperCase() : (root.prev.mono ? "MONO IMAGE - DEFAULT HUE" : "ACCENT " + (root.prev.accentIndex + 1) + " / " + root.prev.candidates.length)) : "ANALYZING..."
                        color: Theme.faint
                        font.family: "monospace"
                        font.pixelSize: 10
                        font.letterSpacing: 1
                    }
                }
            }

            //--- TABS
            Row {
                id: tabRow
                x: 48
                y: 44
                spacing: 30

                Repeater {
                    id: tabRep
                    model: root.tabs

                    delegate: Item {
                        id: t
                        required property var modelData
                        readonly property bool active: WallpaperPickerBridge.tab === modelData.key
                        width: lbl.implicitWidth
                        height: 26

                        Text {
                            id: lbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: t.modelData.label
                            color: (t.active || tm.containsMouse) ? Theme.text : Theme.dim
                            font.family: "monospace"
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            font.letterSpacing: 2
                        }
                        MouseArea {
                            id: tm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperPickerBridge.tab = t.modelData.key
                        }
                    }
                }
            }

            Rectangle {
                id: tabUnderline
                readonly property Item cur: tabRep.count > 0 ? tabRep.itemAt(root.tabIdx) : null
                x: tabRow.x + (cur ? cur.x : 0)
                y: tabRow.y + 24
                width: cur ? cur.width : 0
                height: 2
                color: root.pAccent

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
            }

            //counter: selected / total
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 48
                y: 48
                text: root.pad(root.cursor + 1) + " / " + root.pad(root.n)
                color: root.pAccent
                font.family: "monospace"
                font.pixelSize: 13
                font.letterSpacing: 2
            }

            //placeholder for the tabs that are not build yet
            Text {
                anchors.centerIn: parent
                visible: !root.onOrbit && !root.onPalette && !root.onTrans && !root.onLive && !root.onSettings
                text: "[ " + WallpaperPickerBridge.tab.toUpperCase() + " VIEW ]"
                color: Theme.faint
                font.family: "monospace"
                font.pixelSize: 16
                font.letterSpacing: 4
            }

            //key hints
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 48
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 44
                text: root.onOrbit ? "TYPE TO FIND    ← → ROTATE    ↑ ↓ NEXT MATCH    ENTER APPLY    TAB SWITCH    ESC CLOSE" : (root.onPalette ? "1-4 ACCENT    ← → WALLPAPER    ENTER APPLY    TAB SWITCH    ESC CLOSE" : (root.onTrans ? "↑ ↓ SELECT    ENTER USE    TAB SWITCH    ESC CLOSE" : (root.onLive ? "↑ ↓ SELECT    ENTER TOGGLE    TAB SWITCH    ESC CLOSE" : (root.onSettings ? "↑ ↓ SELECT    ← → CHANGE    ENTER SET    TAB SWITCH    ESC CLOSE" : "TAB SWITCH    ESC CLOSE"))))
                color: Theme.dim
                font.family: "monospace"
                font.pixelSize: 11
                font.letterSpacing: 2
            }
        }
    }
}