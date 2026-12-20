import QtQuick

//Text that "decodes": changed characters start as random glyphs and resolve left to right
Text {
    id: dt

    property string target: ""
    property string charset: "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ#$%&@"
    property int stagger: 70          //ms between each character resolving
    property int base: 250            //ms before the first character resolves
    property bool animate: true
    property var fixedChars: [" ", ":", ",", "·", "-", "."]

    property string _prev: ""
    property var _changed: []
    property int _elapsed: 0
    property bool _ready: false

    font.family: "JetBrainsMono Nerd Font Mono"
    text: target

    function replay(all) {
        var ch = []
        for (var i = 0; i < target.length; i++) {
            if (fixedChars.indexOf(target[i]) >= 0) continue
            if (all || target[i] !== _prev[i]) ch.push(i)
        }
        _changed = ch
        _prev = target
        _elapsed = 0
        if (animate && ch.length > 0) tick.restart()
        else { tick.stop(); dt.text = target }
    }

    function _compose() {
        var s = ""
        for (var i = 0; i < target.length; i++) {
            var order = _changed.indexOf(i)
            if (order < 0 || _elapsed >= base + stagger * order) {
                s += target[i]
            } else {
                s += charset[Math.floor(Math.random() * charset.length)]
            }
        }
        return s
    }

    onTargetChanged: if (_ready) replay(false)
    Component.onCompleted: { _ready = true; replay(true) }

    Timer {
        id: tick
        interval: 40
        repeat: true
        onTriggered: {
            dt._elapsed += interval
            if (dt._elapsed > dt.base + dt.stagger * dt._changed.length + 80) {
                tick.stop()
                dt.text = dt.target
            } else {
                dt.text = dt._compose()
            }
        }
    }
}