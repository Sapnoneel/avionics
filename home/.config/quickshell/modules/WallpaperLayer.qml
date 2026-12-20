import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower

//--- WALLPAPER LAYER -------------------------------------------------------------
//Full-screen window on the background layer showing WallpaperState.current (image or video)
//Two images: the new one loads in the back, then a shader transition reveals it over the front one
PanelWindow {
    id: wall

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#000000"

    WlrLayershell.layer: WlrLayer.Background

    readonly property var modes: ["fade", "radar", "iris", "raster", "glitch", "sketch", "summon", "constellation", "decode"]
    readonly property var durations: [600, 1500, 1200, 1300, 950, 3200, 2600, 2800, 2800]
    readonly property var shaderFiles: ["trans", "trans", "trans", "trans", "trans", "sketch", "summon", "constel", "decode"]
    property int modeIndex: 0
    property bool aFront: true             //which of the two slots is currently the front one
    property bool fading: false
    property bool shaderOn: false
    property string shown: ""              //path on screen (or being revealed)
    property string pending: ""            //path loading in the back slot
    readonly property string wanted: WallpaperState.current
    readonly property Item front: aFront ? slotA : slotB
    readonly property Item back: aFront ? slotB : slotA

    //live wallpapers play only when allowed (not paused by hand, not on battery when that rule is on)
    readonly property bool onBattery: UPower.displayDevice.ready && UPower.displayDevice.state === UPowerDeviceState.Discharging
    property bool fullscreenCovered: false
    readonly property bool wantsFsCheck: WallpaperState.pauseOnFullscreen && front.video && !WallpaperState.livePaused
    readonly property bool allowPlay: !(WallpaperState.livePaused || (WallpaperState.pauseOnBattery && onBattery) || (WallpaperState.pauseOnFullscreen && fullscreenCovered))
    onWantsFsCheckChanged: if (!wantsFsCheck) fullscreenCovered = false

    //text shown in the picker's LIVE tab
    readonly property string liveText: {
        if (!front.video) return "NO LIVE WALLPAPER"
        if (WallpaperState.livePaused) return "PAUSED - MANUAL"
        if (WallpaperState.pauseOnBattery && onBattery) return "PAUSED - ON BATTERY"
        if (WallpaperState.pauseOnFullscreen && fullscreenCovered) return "PAUSED - FULLSCREEN WINDOW"
        return "PLAYING"
    }
    Binding { target: WallpaperState; property: "liveStatus"; value: wall.liveText }

    //fullscreen check: polls only while a live wallpaper is shown and the rule is on
    Timer {
        interval: 2000
        running: wall.wantsFsCheck
        repeat: true
        triggeredOnStart: true
        onTriggered: fsProc.running = true
    }
    Process {
        id: fsProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text)
                    wall.fullscreenCovered = (o.fullscreen || 0) > 0
                } catch (e) {
                    wall.fullscreenCovered = false
                }
            }
        }
    }

    //one wallpaper slot: a still image (also the poster of a video) with a video on top when it is a video
    component WallSlot: Item {
        id: s
        property bool video: false
        property bool allowPlay: true
        property bool pendingSeek: false
        property string path: ""
        property alias still: img
        property alias player: mp
        signal stillReady()

        anchors.fill: parent
        layer.enabled: true

        function applyPolicy() {
            if (!video) return
            if (allowPlay) mp.play()
            else mp.pause()
        }
        onAllowPlayChanged: applyPolicy()

        Image {
            id: img
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true
            onStatusChanged: if (status === Image.Ready) s.stillReady()
        }
        VideoOutput {
            id: vo
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            visible: s.video
        }
        MediaPlayer {
            id: mp
            videoOutput: vo
            loops: MediaPlayer.Infinite
            onMediaStatusChanged: {
                if (mediaStatus === MediaPlayer.LoadedMedia && s.pendingSeek) {
                    s.pendingSeek = false
                    if (duration > 2000) position = 1000        //start where the poster frame was taken
                    s.applyPolicy()
                }
            }
        }
    }

    //file path -> url (spaces and # or ? in file names must be escaped)
    function toUrl(p) {
        return p === "" ? "" : "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F")
    }

    function pickMode() {
        var name = WallpaperState.transition
        if (name === "random") return 1 + Math.floor(Math.random() * 8)
        var i = modes.indexOf(name)
        return i < 0 ? 0 : i
    }

    function load(slot, p) {
        slot.path = p
        var isV = WallpaperState.isVideo(p)
        slot.video = isV
        slot.still.source = toUrl(WallpaperState.stillOf(p))
        if (isV) {
            slot.pendingSeek = true
            slot.player.source = toUrl(p)
            slot.player.play()
        } else {
            slot.player.stop()
            slot.player.source = ""
        }
    }

    function release(slot) {
        slot.player.stop()
        slot.player.source = ""
        slot.video = false
        slot.pendingSeek = false
        slot.path = ""
    }

    function slotReady(s) {
        if (s === back && pending !== "") startFade()
    }

    function refreshStills() {
        var all = [slotA, slotB]
        for (var i = 0; i < all.length; i++) {
            var s = all[i]
            if (s.path !== "" && s.video) s.still.source = toUrl(WallpaperState.stillOf(s.path))
        }
    }

    Connections {
        target: WallpaperState
        function onPostersChanged() { wall.refreshStills() }
    }

    function show(p) {
        if (p === "") return
        if (p === shown) {
            pending = ""
            return
        }
        if (shown === "") {            //first wallpaper after launch: no transition
            shown = p
            load(front, p)
            return
        }
        if (fading) {                 //finish the running transition first
            fade.stop()
            finishFade()
        }
        pending = p
        load(back, p)
        if (back.still.status === Image.Ready) startFade()
    }

    function startFade() {
        if (pending === "") return
        shown = pending
        pending = ""
        modeIndex = pickMode()
        trans.progress = 0
        fading = true
        shaderOn = true
        fade.duration = durations[modeIndex]
        fade.restart()
    }

    function finishFade() {
        if (!fading) return
        fading = false
        shaderOn = false
        release(front)                   //stops the old video, frees the old image
        aFront = !aFront
    }

    onWantedChanged: show(wanted)
    Component.onCompleted: show(wanted)

    NumberAnimation {
        id: fade
        target: trans
        property: "progress"
        from: 0
        to: 1
        easing.type: wall.modeIndex >= 5 ? Easing.Linear : Easing.InOutSine
        onStopped: wall.finishFade()
    }

    //both slots stay visible; the front one is on top. Layering makes them texture sources for the shader
    WallSlot {
        id: slotA
        z: wall.aFront ? 1 : 0
        allowPlay: wall.allowPlay
        onStillReady: wall.slotReady(slotA)
    }

    WallSlot {
        id: slotB
        z: wall.aFront ? 0 : 1
        allowPlay: wall.allowPlay
        onStillReady: wall.slotReady(slotB)
    }

    //glyph atlas for the Decode transition (tiny, hidden behind the wallpaper slots)
    Image {
        id: glyphImg
        source: Qt.resolvedUrl("shaders/glyphs.png")
        x: 0
        y: 0
        width: 4
        height: 4
        z: -1
        smooth: true
    }

    ShaderEffect {
        id: trans
        anchors.fill: parent
        z: 5
        visible: wall.shaderOn
        property variant oldTex: wall.aFront ? slotA : slotB
        property variant newTex: wall.aFront ? slotB : slotA
        property variant glyphTex: glyphImg
        property real progress: 0
        property real aspect: width / Math.max(1, height)
        property int mode: wall.modeIndex
        property color accent: Theme.accent
        property size texel: Qt.size(1 / Math.max(1, width), 1 / Math.max(1, height))
        fragmentShader: Qt.resolvedUrl("shaders/" + wall.shaderFiles[wall.modeIndex] + ".frag.qsb")
    }
}