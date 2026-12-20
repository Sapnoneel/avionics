import QtQuick

//Glyph-stream password indicator: starts at minCells, grows one cell per typed character
Item {
    id: field

    property int typedLen: 0
    property bool failed: false
    property bool verifying: false
    property bool lockedOut: false
    property int activity: 0           //bump on every key press

    property int minCells: 5
    property int maxCells: 32
    property int cellW: 20

    property bool granted: false

    //Last typed length, kept while verifying / denied / locked out so the box doesn't collapse mid-animation
    property int holdLen: 0
    onTypedLenChanged: if (typedLen > 0) holdLen = typedLen

    readonly property bool busy: failed || verifying || lockedOut || granted
    readonly property int shownCells: Math.max(minCells, Math.min(maxCells, typedLen > 0 ? typedLen : (busy ? holdLen : 0)))

    property real boxW: shownCells * cellW + 36
    Behavior on boxW { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    property var cells: []
    property int _tick: 0
    property int _burst: 0             //ms of scramble left
    property real shakeX: 0
    readonly property string glyphs: "▓▒░#%&@$01"

    //Constant width so the parent Column stays put; the frame grows inside it
    implicitWidth: maxCells * cellW + 36
    implicitHeight: 46

    onActivityChanged: _burst = 260
    onFailedChanged: if (failed) shake.restart()

    SequentialAnimation {
        id: shake
        NumberAnimation { target: field; property: "shakeX"; to: -14; duration: 45 }
        NumberAnimation { target: field; property: "shakeX"; to: 12; duration: 60 }
        NumberAnimation { target: field; property: "shakeX"; to: -8; duration: 60 }
        NumberAnimation { target: field; property: "shakeX"; to: 5; duration: 50 }
        NumberAnimation { target: field; property: "shakeX"; to: 0; duration: 50 }
    }

    function rnd() { return glyphs[Math.floor(Math.random() * glyphs.length)] }

    function scanner() {
        var m = 2 * (shownCells - 1)
        if (m <= 0) return 0
        var p = Math.floor(_tick / 2) % m
        return p < shownCells ? p : m - p
    }

    function sweepCenter() { return (_tick % (shownCells + 4)) - 2 }

    function lastIdx() { return Math.min(typedLen, shownCells) - 1 }

    function step() {
        _tick += 1
        var out = []
        for (var i = 0; i < shownCells; i++) {
            var c
            if (granted) c = "█"
            else if (failed) c = (Math.random() < 0.5) ? "X" : rnd()
            else if (lockedOut) c = "▪"
            else if (verifying) c = (Math.abs(i - sweepCenter()) <= 1) ? "█" : "·"
            else if (typedLen > 0) c = (i < typedLen) ? ((_burst > 0 && i === lastIdx()) ? rnd() : "▓") : "·"
            else c = (i === scanner()) ? "▮" : "·"
            out.push(c)
        }
        cells = out
        if (_burst > 0) _burst -= 60
    }

    function colorFor(i) {
        if (granted) return "#55ff99"
        if (failed) return "#ff5555"
        if (lockedOut) return "#6a2a2a"
        if (verifying) return (Math.abs(i - sweepCenter()) <= 1) ? "#66ccff" : "#2a3a44"
        if (typedLen > 0) {
            if (i >= typedLen) return "#2a2a35"
            return (_burst > 0 && i === lastIdx()) ? "#ffffff" : "#b8b8cc"
        }
        return (i === scanner()) ? "#9a9aad" : "#33333f"
    }

    function frameColor() {
        if (granted) return "#55ff99"
        if (failed) return "#ff5555"
        if (lockedOut) return "#6a2a2a"
        if (verifying) return "#66ccff"
        if (typedLen > 0) return "#9a9aad"
        return "#2a2a35"
    }

    Timer {
        interval: 60
        repeat: true
        running: true
        onTriggered: field.step()
    }

    Rectangle {
        x: (field.width - field.boxW) / 2 + field.shakeX
        width: parent.boxW
        height: parent.height
        color: "transparent"
        border.width: 1
        border.color: (field._tick >= 0) ? field.frameColor() : "#2a2a35"
    }

    Row {
        x: (field.width - width) / 2 + field.shakeX
        y: (field.height - height) / 2

        Repeater {
            model: field.shownCells

            Text {
                width: field.cellW
                height: field.implicitHeight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: field.cells.length > index ? field.cells[index] : "·"
                color: (field._tick >= 0) ? field.colorFor(index) : "#33333f"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 22
            }
        }
    }
}