import QtQuick
import Quickshell
import Quickshell.Wayland

//--- MEDIA PANEL (NOW BAR) ---------------------------------------------------
//Same structure as the other panels: transparent full-screen window, HUD body inside it, click outside dismisses
//Opens to the right of the bar, centered vertically on the Cava widget that was clicked
//Progress = thin line + a small cluster of bars at the playhead driven by live cava levels (no fake waveform)
PanelWindow {
    id: panel

    readonly property int panelW: 400
    readonly property int panelH: 196 + (hasPlayer ? 28 : 0) + (mixSection.visible ? mixSection.height + 8 : 0)
    property bool mixOpen: false
    readonly property color accent: Theme.hud
    readonly property bool open: MediaBridge.panelVisible

    //live audio levels from the bar's Cava widget (0-8 per bar); set in shell.qml
    property var cavaLevels: []
    property real burstGain: 1.0                 //how hard the bars at the playhead jump
    readonly property int clusterN: 5            //bars in the playhead cluster (odd, so one is the center)

    readonly property var pl: MediaBridge.player
    readonly property bool hasPlayer: pl !== null && pl !== undefined
    readonly property bool playingNow: open && hasPlayer && pl.isPlaying
    readonly property real len: hasPlayer && pl.length > 0 ? pl.length : 0
    readonly property real pos: hasPlayer ? pl.position : 0

    //locally interpolated position: ticks at -30fps and is gently pulled toward the real (250ms-stepped) MPRIS position
    property real smoothPos: 0
    readonly property real smoothFrac: len > 0 ? Math.max(0, Math.min(1, smoothPos / len)) : 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close animation plays
    visible: open || body.opacity > 0.01

    function fmt(s) {
        s = Math.max(0, Math.floor(s))
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        var r = s % 60
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    function placeY() {
        var sh = screen ? screen.height : 1080
        return Math.max(16, Math.min(sh - panelH - 16, MediaBridge.anchorY - panelH / 2))
    }

    function seekTo(f) {
        if (!hasPlayer || !pl.canSeek || len <= 0) return
        pl.position = Math.max(0, Math.min(1, f)) * len
        pl.positionChanged()
    }
    function seekRel(d) { if (len > 0) seekTo((pos + d) / len) }
    function playPause() { if (hasPlayer) pl.togglePlaying() }
    function goNext() { if (hasPlayer && pl.canGoNext) pl.next() }
    function goPrev() { if (hasPlayer && pl.canGoPrevious) pl.previous() }

    //position is not pushed by MPRIS: nudge it while something plays
    Timer {
        interval: 250
        repeat: true
        running: panel.playingNow
        onTriggered: panel.pl.positionChanged()
    }

    //smooth playhead: advance in real time, blend toward the reported position, snap on big jumps (seek / new track)
    Timer {
        interval: 33
        repeat: true
        running: panel.open && panel.hasPlayer
        onTriggered: {
            var target = panel.pos
            if (!panel.pl.isPlaying) { panel.smoothPos = target; return }
            var next = panel.smoothPos + 0.033
            var err = target - next
            panel.smoothPos = Math.abs(err) > 1.5 ? target : next + err * 0.1
        }
    }
    onOpenChanged: {
        if (open) {
            AudioSinks.refresh()
            AudioApps.refresh()
            if (hasPlayer) { pl.positionChanged(); smoothPos = pos }
        } else {
            mixOpen = false
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: panel.open && panel.mixOpen
        onTriggered: AudioApps.refresh()
    }

    //catch devices connecting/disconnecting while the panel is open
    Timer {
        interval: 2500
        repeat: true
        running: panel.open
        onTriggered: AudioSinks.refresh()
    }

    Shortcut { sequence: "Escape"; enabled: panel.open; onActivated: MediaBridge.close() }
    Shortcut { sequence: "Space"; enabled: panel.open; onActivated: panel.playPause() }
    Shortcut { sequence: "Left"; enabled: panel.open; onActivated: panel.seekRel(-5) }
    Shortcut { sequence: "Right"; enabled: panel.open; onActivated: panel.seekRel(5) }
    Shortcut { sequence: "N"; enabled: panel.open; onActivated: panel.goNext() }
    Shortcut { sequence: "P"; enabled: panel.open; onActivated: panel.goPrev() }

    //transport button (inline components cannot see outer ids, so it only uses Theme)
    component CtlButton: Rectangle {
        id: btn
        property string glyph: ""
        property bool active: true
        signal clicked()
        width: 36
        height: 24
        color: ma.containsMouse && btn.active ? Theme.hudSel : Theme.hudBg
        border.color: Theme.hud
        border.width: 1
        opacity: btn.active ? 1 : 0.35
        Behavior on color { ColorAnimation { duration: Theme.durFast } }

        Text {
            anchors.centerIn: parent
            text: btn.glyph
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12
            color: Theme.hudText
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            onClicked: if (btn.active) btn.clicked()
        }
    }

    //click anywhere outside the panel body = dismisses
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: MediaBridge.close()
        enabled: panel.open
    }

    Item {
        id: body
        x: 52
        y: panel.placeY()
        width: panel.panelW
        height: panel.panelH
        opacity: panel.open ? 1 : 0
        scale: panel.open ? 1 : Theme.popScale
        transformOrigin: Item.Left
        transform: Translate {
            x: panel.open ? 0 : -14
            Behavior on x {
                NumberAnimation {
                    duration: panel.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
                }
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: panel.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: panel.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
            }
        }

        ClipboardFrame {
            anchors.fill: parent
            accentColor: panel.accent
        }

        //swallow clicks on empty panel areas so they don't reach the backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Item {
            anchors.fill: parent
            anchors.margins: 14

            //--- COVER --------------------------------------------------------
            Rectangle {
                id: cover
                anchors.left: parent.left
                anchors.top: parent.top
                width: 88
                height: 88
                color: Theme.hudDeep
                border.color: panel.accent
                border.width: 1

                Image {
                    id: art
                    anchors.fill: parent
                    anchors.margins: 1
                    source: panel.hasPlayer ? panel.pl.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: "\uf001"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 26
                    color: Theme.hudMute
                }
            }

            //--- INFO COLUMN ------------------------------------------------------------------
            Item {
                id: info
                anchors.left: cover.right
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.top: parent.top
                height: cover.height

                //player chip (click = next player when several are running)
                Rectangle {
                    id: chip
                    visible: panel.hasPlayer
                    anchors.left: parent.left
                    anchors.top: parent.top
                    width: chipText.implicitWidth + 16
                    height: 18
                    color: Theme.hudBg
                    border.color: panel.accent
                    border.width: 1

                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: panel.hasPlayer
                            ? (panel.pl.identity + (MediaBridge.players.length > 1
                                ? "  " + (MediaBridge.players.indexOf(panel.pl) + 1) + "/" + MediaBridge.players.length : "")).toUpperCase()
                            : ""
                        font.family: "monospace"
                        font.pixelSize: 9
                        color: Theme.hudText
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: MediaBridge.players.length > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaBridge.cycle()
                    }
                }

                Text {
                    id: titleText
                    anchors.top: chip.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    text: panel.hasPlayer ? (panel.pl.trackTitle || "Unknown title") : "NOTHING PLAYING"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.bold: true
                    color: panel.hasPlayer ? Theme.hudText : Theme.hudMute
                }
                Text {
                    anchors.top: titleText.bottom
                    anchors.topMargin: 2
                    anchors.left: parent.left
                    anchors.right: parent.right
                    visible: panel.hasPlayer
                    text: panel.hasPlayer ? panel.pl.trackArtist : ""
                    elide: Text.ElideRight
                    font.family: "monospace"
                    font.pixelSize: 11
                    color: Theme.hudBody
                }
            }

            //--- Progress: thin line + live cluster at the playhead -----------------------------------------
            Item {
                id: waveBox
                visible: panel.hasPlayer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: cover.bottom
                anchors.topMargin: 12
                height: 36

                Item {
                    id: wave
                    anchors.fill: parent
                    clip: true

                    property real dragFrac: -1           //>= 0 while the user is scrubbing
                    readonly property real playX: (dragFrac >= 0 ? dragFrac : panel.smoothFrac) * width
                    readonly property int pitch: 4

                    //dim line = whole track, bright line = played part
                    Rectangle {
                        id: baseLine
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 2
                        color: Theme.hud
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: wave.playX
                        height: 2
                        color: Theme.hudText
                    }

                    //cluster: center bar follows the first cava band (bass), outer bars taper off
                    Repeater {
                        model: panel.clusterN

                        Rectangle {
                            readonly property int mid: (panel.clusterN - 1) / 2
                            readonly property real taper: 1 - Math.abs(index - mid) / (panel.clusterN / 2 + 0.5)
                            readonly property var lv: panel.cavaLevels
                            readonly property real level: (panel.playingNow && lv && lv.length > 0)
                                ? (lv[Math.abs(index - mid) % lv.length] || 0) / 8 : 0

                            x: wave.playX + (index - mid) * wave.pitch -width / 2
                            width: 2
                            height: Math.max(3, Math.min(wave.height, (4 + taper * 8) + level * taper * (wave.height - 12) * panel.burstGain))
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1
                            color: Theme.hudText

                            Behavior on height { NumberAnimation { duration : 60 } }
                        }
                    }

                    //click = seek there, drag = scrub (committed on release so the player isn't flooded)
                    MouseArea {
                        anchors.fill: parent
                        enabled: panel.hasPlayer && panel.pl.canSeek
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                        function frac(mx) { return Math.max(0, Math.min(1, mx / width)) }

                        onPressed: (mouse) => wave.dragFrac = frac(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) wave.dragFrac = frac(mouse.x) }
                        onReleased: {
                            if (wave.dragFrac >= 0) panel.seekTo(wave.dragFrac)
                            wave.dragFrac = -1
                        }
                        onCanceled: wave.dragFrac = -1
                    }
                }
            }

            //--- BOTTOM ROW: elapsed | transport | total ------------------------------------------------
            Item {
                id: bottomRow
                visible: panel.hasPlayer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: waveBox.bottom
                anchors.topMargin: 8
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.fmt(wave.dragFrac >= 0 ? wave.dragFrac * panel.len : panel.smoothPos)
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: Theme.hudSub
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    CtlButton {
                        glyph: "\uf048"
                        active: panel.hasPlayer && panel.pl.canGoPrevious
                        onClicked: panel.goPrev()
                    }
                    CtlButton {
                        glyph: panel.hasPlayer && panel.pl.isPlaying ? "\uf04c" : "\uf04b"
                        onClicked: panel.playPause()
                    }
                    CtlButton {
                        glyph: "\uf051"
                        active: panel.hasPlayer && panel.pl.canGoNext
                        onClicked: panel.goNext()
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.len > 0 ? panel.fmt(panel.len) : "--:--"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: Theme.hudSub
                }
            }

            //--- OUTPUT SWITCHER (only when there is more than one sink) ---------------------------------------------
            Row {
                id: outputRow
                visible: panel.hasPlayer
                anchors.left: parent.left
                anchors.top: bottomRow.bottom
                anchors.topMargin: 8
                spacing: 6

                Repeater {
                    model: AudioSinks.sinks.length > 1 ? AudioSinks.sinks : []

                    Rectangle {
                        id: sinkChip
                        required property var modelData
                        readonly property bool cur: modelData.def
                        readonly property string glyph: modelData.kind === "bt" ? "\uf025"
                                                       : modelData.kind === "hdmi" ? "\uf26c" : "\uf028"
                        readonly property string label: {
                            var l = modelData.kind === "bt" ? modelData.desc
                                  : modelData.kind === "hdmi" ? "HDMI" : "SPEAKERS"
                            l = l.toUpperCase()
                            return l.length > 16 ? l.slice(0, 15) + "…" : l
                        }

                        width: sinkText.implicitWidth + 18
                        height: 20
                        color: cur ? Theme.hudSel : Theme.hudBg
                        border.color: cur ? Theme.hudText : Theme.hud
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }

                        Text {
                            id: sinkText
                            anchors.centerIn: parent
                            text: sinkChip.glyph + "  " + sinkChip.label
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: sinkChip.cur ? Theme.hudText : Theme.hudSub
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: sinkChip.cur ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: if (!sinkChip.cur) AudioSinks.select(sinkChip.modelData.name)
                        }
                    }
                }

                Rectangle {
                    id: mixChip
                    width: mixText.implicitWidth + 18
                    height: 20
                    color: panel.mixOpen ? Theme.hudSel : Theme.hudBg
                    border.color: panel.mixOpen ? Theme.hudText : Theme.hud
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }

                    Text {
                        id: mixText
                        anchors.centerIn: parent
                        text: "\uf1de  MIX"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: panel.mixOpen ? Theme.hudText : Theme.hudSub
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            panel.mixOpen = !panel.mixOpen
                            if (panel.mixOpen) AudioApps.refresh()
                        }
                    }
                }
            }

            //--- PER-APP MIXER (opens from the MIX chip) ----------------------------------------------------
            Column {
                id: mixSection
                visible: panel.mixOpen && panel.hasPlayer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: outputRow.bottom
                anchors.topMargin: 8
                spacing: 4

                Text {
                    visible: AudioApps.apps.length === 0
                    text: "NO APP AUDIO"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: Theme.hudMute
                }

                Repeater {
                    model: AudioApps.apps.slice(0, 5)

                    Item {
                        id: mrow
                        required property var modelData
                        width: mixSection.width
                        height: 22

                        property real dragVal: -1               //>= 0 while this slider is being dragged
                        readonly property real vol: Math.min(100, dragVal >= 0 ? dragVal : modelData.vol)

                        //throttle writes while dragging
                        Timer {
                            interval: 70
                            repeat: true
                            running: mrow.dragVal >= 0
                            onTriggered: AudioApps.setVolume(mrow.modelData.id, mrow.dragVal)
                        }

                        Text {
                            id: mname
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 84
                            text: mrow.modelData.app.toUpperCase()
                            elide: Text.ElideRight
                            font.family: "monospace"
                            font.pixelSize: 10
                            color: Theme.hudBody
                            opacity: mrow.modelData.mute ? 0.45 : 1
                        }

                        Rectangle {
                            id: mmute
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 18
                            color: Theme.hudBg
                            border.color: mrow.modelData.mute ? Theme.hudHot : Theme.hud
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: mrow.modelData.mute ? "\uf026" : "\uf028"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                color: mrow.modelData.mute ? Theme.hudHot : Theme.hudText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioApps.setMute(mrow.modelData.id, !mrow.modelData.mute)
                            }
                        }

                        Text {
                            id: mpct
                            anchors.right: mmute.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(mrow.vol) + "%"
                            font.family: "monospace"
                            font.pixelSize: 10
                            color: Theme.hudSub
                            opacity: mrow.modelData.mute ? 0.45 : 1
                        }

                        Item {
                            id: mtrack
                            anchors.left: mname.right
                            anchors.leftMargin: 8
                            anchors.right: mpct.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            height: 14
                            opacity: mrow.modelData.mute ? 0.45 : 1

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 2
                                color: Theme.hud
                            }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: mtrack.width * mrow.vol / 100
                                height: 2
                                color: Theme.hudText
                            }
                            Rectangle {
                                x: mtrack.width * mrow.vol / 100 - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 10
                                color: Theme.hudText
                            }

                            //click = set there, drag = scrub
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                function pct(mx) { return Math.max(0, Math.min(100, mx / width * 100)) }

                                onPressed: (mouse) => {
                                    AudioApps.dragging = true
                                    mrow.dragVal = pct(mouse.x)
                                }
                                onPositionChanged: (mouse) => { if (pressed) mrow.dragVal = pct(mouse.x) }
                                onReleased: {
                                    var id = mrow.modelData.id
                                    var v = mrow.dragVal
                                    AudioApps.dragging = false
                                    mrow.dragVal = -1
                                    if (v >= 0) {
                                        AudioApps.setVolume(id, v)
                                        AudioApps.commitVolume(id, v)
                                    }
                                }
                                onCanceled: {
                                    AudioApps.dragging = false
                                    mrow.dragVal = -1
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}