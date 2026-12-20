import QtQuick
import  Quickshell
import Quickshell.Networking
import Quickshell.Services.UPower

//--- HOME SECTION ------------------------------------------------------
//Toggle tiles, volume and brightness rulers, and launchers for the other modules
Item {
    id: home

    property var adapter: null           //BluetoothAdapter or null
    property string wifiName: ""         //connected network, fed by the hub
    property bool active: false          //hub open and this section showing

    property int row: 0                  //0 tiles, 1 volume, 2 brightness, 3 launchers
    property int tileCol: 0
    property int launchCol: 0
    property bool volDragging: false
    property real volDragFrac: 0
    property bool briDragging: false
    property real briDragFrac: 0
    property string clockText: ""

    //entrance: elements appear one after another when HOME becomes active
    readonly property real introTotal: 8 * Theme.stagger + Theme.durSlow
    property real introMs: introTotal
    function prog(i) { return Math.max(0, Math.min(1, (introMs - i * Theme.stagger) / Theme.durSlow)) }
    function ease(p) { return 1 - Math.pow(1 - p, 3) }
    onActiveChanged: if (active) introAnim.restart()
    NumberAnimation {
        id: introAnim
        target: home
        property: "introMs"
        from: 0
        to: home.introTotal
        duration: home.introTotal
    }

    component Mono: Text {
        font.family: "monospace"
        font.pixelSize: 12
        color: Theme.textMain
    }

    //--- state
    readonly property bool btOn: adapter !== null && adapter.enabled
    readonly property bool airOn: !Networking.wifiEnabled && !btOn
    readonly property var btNames: {
        if (!adapter) return []
        var out = []
        var v = adapter.devices.values
        for (var i = 0; i < v.length; i++)
            if (v[i].connected) out.push(v[i].name)
        return out
    }
    readonly property string btSub: !adapter ? "NO ADAPTER" : (!btOn ? "RADIO OFF" : (btNames.length === 0 ? "NO DEVICE" : (btNames.length === 1 ? btNames[0] : btNames.length + " CONNECTED")))

    function profileName() {
        var p = PowerProfiles.profile
        if (p === PowerProfile.PowerSaver) return "POWER SAVER"
        if (p === PowerProfile.Performance) return "PERFORMANCE"
        return "BALANCED"
    }

    readonly property var tiles: [
        {key: "wifi", label: "WI-FI", glyph: "\uf1eb", on: Networking.wifiEnabled, value: Networking.wifiEnabled ? "ON" : "OFF",
          sub: Networking.wifiEnabled ? (wifiName !== "" ? wifiName : "NOT CONNECTED") : "RADIO OFF" },
        { key: "bt", label: "BLUETOOTH", glyph: "\uf293", on: btOn, value: btOn ? "ON" : "OFF", sub: btSub },
        { key: "dnd", label: "DO NOT DISTURB", glyph: "\uf1f6", on: NotificationsBridge.dnd, value: NotificationsBridge.dnd ? "ON" : "OFF",
          sub: NotificationsBridge.dnd ? "TOASTS MUTED" : "TOASTS SHOWN" },
        { key: "air", label: "AIRPLANE MODE", glyph: "\uf072", on: airOn, value: airOn ? "ON" : "OFF", sub: airOn ? "RADIOS OFF" : "RADIOS ON" },
        { key: "power", label: "POWER PROFILE", glyph: "\uf0e7", on: PowerProfiles.profile === PowerProfile.Performance, value: profileName(),
          sub: PowerProfiles.hasPerformanceProfile ? "CLICK TO CYCLE" : "NO PERFORMANCE MODE" }
    ]

    readonly property var launchers: [
        { label: "CLOCK", target: "clock", fn: "toggle" },
        { label: "CLIPBOARD", target: "clipboard", fn: "toggle" },
        { label: "NOTIFICATIONS", target: "notifcenter", fn: "toggle" },
        { label: "WALLPAPERS", target: "wallpaperpicker", fn: "toggle" },
        { label: "SCREENSHOT", target: "screenshot", fn: "region" },
        { label: "POWER", target: "powercontrols", fn: "toggle" }
    ]

    //--- actions
    function activateTile(key) {
        if (key === "wifi") {
            Networking.wifiEnabled = !Networking.wifiEnabled
        } else if (key === "bt") {
            if (adapter) adapter.enabled = !adapter.enabled
        } else if (key === "dnd") {
            NotificationsBridge.dnd = !NotificationsBridge.dnd
        } else if (key === "air") {
            var turnOn = airOn
            Networking.wifiEnabled = true
            if (adapter) adapter.enabled = turnOn
        } else if (key === "power") {
            var p = PowerProfiles.profile
            if (p === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced
            else if (p === PowerProfile.Balanced) PowerProfiles.profile = PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.PowerSaver
            else PowerProfiles.profile = PowerProfile.PowerSaver
        }
    }

    function sendVolume(f) { Quickshell.execDetached(["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", f.toFixed(3)]) }
    function unmute() { if (VolumeStats.isMuted) Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"]) }
    function toggleMute() { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]) }
    function sendBrightness(f) { Quickshell.execDetached(["brightnessctl", "-e4", "-n2", "set", Math.round(f * 100) + "%"]) }

    function adjustVolume(d) {
        var next = Math.max(0, Math.min(100, VolumeStats.volumePercent + d * 5))
        unmute()
        sendVolume(next / 100)
    }
    function adjustBrightness(d) {
        var next = Math.max(0, Math.min(100, BrightnessStats.brightnessPercent + d * 5))
        sendBrightness(next / 100)
    }

    //opens another module: close the hub first, then give it a moment to fade so it is not captured/overlapped
    function launch(l) {
        HubBridge.close()
        Quickshell.execDetached(["sh", "-c", "sleep 0.4; qs ipc call " + l.target + " " + l.fn])
    }

    //--- key handling, driven from the hub
    function navigate(d) { row = Math.max(0, Math.min(3, row + d)) }
    function horizontal(d) {
        if (row === 0) tileCol = Math.max(0, Math.min(tiles.length - 1, tileCol + d))
        else if (row === 1) adjustVolume(d)
        else if (row === 2) adjustBrightness(d)
        else launchCol = Math.max(0, Math.min(launchers.length - 1, launchCol + d))
    }
    function enter() {
        if (row === 0) activateTile(tiles[tileCol].key)
        else if (row === 1) toggleMute()
        else if (row === 3) launch(launchers[launchCol])
    }

    Timer {
        interval: 15000
        running: home.active
        repeat: true
        triggeredOnStart: true
        onTriggered: home.clockText = Qt.formatDateTime(new Date(), "ddd d MMM   hh:mm AP")
    }
    Timer {
        interval: 70
        repeat: true
        running: home.volDragging
        onTriggered: home.sendVolume(home.volDragFrac)
    }
    Timer {
        interval: 70
        repeat: true
        running: home.briDragging
        onTriggered: home.sendBrightness(home.briDragFrac)
    }

    //--- ruler: rising spikes; filled up to the value; Drag, wheel
    component Ruler: Item {
        id: rl
        property real fraction: 0
        property bool dim: false
        signal pressedAt(real f)
        signal draggedTo(real f)
        signal committed(real f)
        signal stepped(int d)

        height: 36
        readonly property int tickN: 64

        Repeater {
            model: rl.tickN
            delegate: Rectangle {
                required property int index
                readonly property bool lit: (index + 0.5) / rl.tickN <= rl.fraction
                x: index * (rl.width / rl.tickN)
                width: Math.max(2, rl.width / rl.tickN - 3)
                height: 8 + (index / rl.tickN) * 28
                y: rl.height - height
                color: lit ? (rl.dim ? Theme.textMuted : Theme.accent) : Theme.border
                opacity: lit ? 1 : 0.5
                Behavior on color { ColorAnimation { duration: Theme.durFast } }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function frac(mx) { return Math.max(0, Math.min(1, mx / width)) }
            onPressed: (m) => rl.pressedAt(frac(m.x))
            onPositionChanged: (m) => { if (pressed) rl.draggedTo(frac(m.x)) }
            onReleased: (m) => rl.committed(frac(m.x))
            onWheel: (w) => rl.stepped(w.angleDelta.y > 0 ? 1 : -1)
        }
    }

    //--- header
    Mono {
        id: title
        anchors.left: parent.left
        anchors.top: parent.top
        text: "HOME"
        font.bold: true
        font.pixelSize: 15
        font.letterSpacing: 2
    }
    Mono {
        anchors.right: parent.right
        anchors.verticalCenter: title.verticalCenter
        text: home.clockText
        color: Theme.textMuted
        font.pixelSize: 10
        font.letterSpacing: 2
    }

    //--- tiles
    Row {
        id: tilesRow
        anchors.left: parent.left
        anchors.right: parent.right
        y: 44
        height: 150
        spacing: 12

        Repeater {
            model: home.tiles
            delegate: Item {
                id: tile
                required property var modelData
                required property int index
                readonly property bool sel: home.active && home.row === 0 && home.tileCol === index
                readonly property bool on: modelData.on

                width: (tilesRow.width - 4 * tilesRow.spacing) / 5
                height: tilesRow.height
                scale: tileMouse.pressed ? Theme.pressScale : 1
                opacity: home.ease(home.prog(index))
                transform: Translate { y: (1 - home.ease(home.prog(index))) * 14 }
                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: tile.sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                        : (tileMouse.containsMouse ? Theme.surface : Qt.rgba(Theme.field.r, Theme.field.g, Theme.field.b, 0.55))
                    border.width: tile.sel ? 2 : 1
                    border.color: tile.sel ? Theme.accent : (tile.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : Theme.hairline)
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.durFast } }
                }
                //state bar along the top
                Rectangle {
                    width: parent.width
                    height: 3
                    color: Theme.accent
                    opacity: tile.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
                }

                Mono {
                    x: 14
                    y: 16
                    text: tile.modelData.label
                    color: Theme.textMuted
                    font.pixelSize: 9
                    font.letterSpacing: 2
                }
                Text {
                    x: 14
                    y: 40
                    text: tile.modelData.glyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 30
                    color: tile.on ? Theme.accent : Theme.textMuted
                    Behavior on color { ColorAnimation { duration: Theme.durNormal } }
                }
                Mono {
                    x: 14
                    y: parent.height - 52
                    width: parent.width - 28
                    elide: Text.ElideRight
                    text: tile.modelData.value
                    font.pixelSize: 15
                    font.bold: true
                    color: tile.on ? Qt.lighter(Theme.accent, 1.5) : Theme.text
                }
                Mono {
                    x: 14
                    y: parent.height - 28
                    width: parent.width - 28
                    elide: Text.ElideRight
                    text: tile.modelData.sub
                    font.pixelSize: 9
                    color: Theme.textMuted
                }

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        home.row = 0
                        home.tileCol = tile.index
                        home.activateTile(tile.modelData.key)
                    }
                }
            }
        }
    }

    //--- rulers
    Column {
        id: rulers
        anchors.left: parent.left
        anchors.right: parent.right
        y: 220
        spacing: 14

        //volume
        Item {
            width: parent.width
            height: 58
            opacity: home.ease(home.prog(5))
            readonly property bool sel: home.active && home.row === 1
            Rectangle {
                width: 3
                height: parent.height
                color: Theme.accent
                opacity: parent.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
            }
            Mono {
                x: 16
                y: 4
                text: "VOLUME"
                color: parent.sel ? Theme.text : Theme.textMuted
                font.pixelSize: 10
                font.letterSpacing: 2
            }
            Mono {
                x: 16
                y: 22
                text: (VolumeStats.isMuted && !home.volDragging) ? "MUTED  (↵ UNMUTE)" : "↵ MUTE"
                color: (VolumeStats.isMuted && !home.volDragging) ? Theme.hudHot : Theme.faint
                font.pixelSize: 9
                font.letterSpacing: 1
            }
            Ruler {
                x: 190
                y: 14
                width: parent.width - 190 - 90
                fraction: home.volDragging ? home.volDragFrac : VolumeStats.volumePercent / 100
                dim: VolumeStats.isMuted && !home.volDragging
                onPressedAt: (f) => { home.row = 1; home.volDragging = true; home.volDragFrac = f; home.unmute(); home.sendVolume(f) }
                onDraggedTo: (f) => home.volDragFrac = f
                onCommitted: (f) => { home.volDragging = false; home.sendVolume(f) }
                onStepped: (d) => home.adjustVolume(d)
            }
            Mono {
                anchors.right: parent.right
                y: 12
                text: Math.round((home.volDragging ? home.volDragFrac * 100 : VolumeStats.volumePercent)) + "%"
                font.pixelSize: 20
                font.bold: true
                color: (VolumeStats.isMuted && !home.volDragging) ? Theme.textMuted : Theme.text
            }
        }

        //brightness
        Item {
            width: parent.width
            height: 58
            opacity: home.ease(home.prog(6))
            readonly property bool sel: home.active && home.row === 2
            Rectangle {
                width: 3
                height: parent.height
                color: Theme.accent
                opacity: parent.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
            }
            Mono {
                x: 16
                y: 4
                text: "BRIGHTNESS"
                color: parent.sel ? Theme.text : Theme.textMuted
                font.pixelSize: 10
                font.letterSpacing: 2
            }
            Mono {
                x: 16
                y: 22
                text: "← → ADJUST"
                color: Theme.faint
                font.pixelSize: 9
                font.letterSpacing: 1
            }
            Ruler {
                x: 190
                y: 14
                width: parent.width - 190 - 90
                fraction: home.briDragging ? home.briDragFrac : BrightnessStats.brightnessPercent / 100
                onPressedAt: (f) => { home.row = 2; home.briDragging = true; home.briDragFrac = f; home.sendBrightness(f) }
                onDraggedTo: (f) => home.briDragFrac = f
                onCommitted: (f) => { home.briDragging = false; home.sendBrightness(f) }
                onStepped: (d) => home.adjustBrightness(d)
            }
            Mono {
                anchors.right: parent.right
                y: 12
                text: Math.round((home.briDragging ? home.briDragFrac * 100 : BrightnessStats.brightnessPercent)) + "%"
                font.pixelSize: 20
                font.bold: true
            }
        }
    }

    //--- launchers
    Mono {
        x: 0
        y: 372
        text: "OPEN"
        color: Theme.textMuted
        opacity: home.ease(home.prog(7))
        font.pixelSize: 9
        font.letterSpacing: 2
    }
    Row {
        id: launchRow
        x: 0
        y: 392
        spacing: 10
        opacity: home.ease(home.prog(7))

        Repeater {
            model: home.launchers
            delegate: HudButton {
                required property var modelData
                required property int index
                width: 140
                height: 34
                fontSize: 10
                label: modelData.label
                active: home.active && home.row === 3 && home.launchCol === index
                onClicked: { home.row = 3; home.launchCol = index; home.launch(modelData) }
            }
        }
    }

    Mono {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        text: "↑↓ ROW   ←→ SELECT / ADJUST   ↵ ACTIVATE   TAB SWITCH SECTION"
        color: Theme.faint
        font.pixelSize: 9
        font.letterSpacing: 1
    }
}