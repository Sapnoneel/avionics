import QtQuick

//Lock-in transition: the pre-lock screenshot is cut into horizontal strips that close centre-out, revealing the lock screen underneath
Item {
    id: shutter

    property string source: ""
    property int strips: 27
    property int duration: 260             //ms for one strip to close
    property int stagger: 22               //ms between neighbouring strips
    property bool done: false
    property real t: 0

    readonly property real total: stagger * Math.ceil(strips / 2) + duration
    readonly property real stripH: Math.ceil(height / strips)

    visible: source !== "" && !done

    function play() {
        done = false
        t = 0
        anim.restart()
    }

    NumberAnimation {
        id: anim
        target: shutter
        property: "t"
        from: 0
        to: shutter.total
        onFinished: shutter.done = true
    }

    Repeater {
        model: shutter.strips

        Item {
            id: strip
            readonly property real delay: Math.abs(index - (shutter.strips - 1) / 2) * shutter.stagger
            readonly property real p: Math.max(0, Math.min(1, (shutter.t - delay) / shutter.duration))
            readonly property real k: 1 - p * p
            width: shutter.width
            height: shutter.stripH * k
            y: index * shutter.stripH + shutter.stripH * (1 - k) / 2
            clip: true
            visible: k > 0.001

            Image {
                y: -strip.y
                width: shutter.width
                height: shutter.height
                source: shutter.source
                fillMode: Image.Stretch
                asynchronous: false
                cache: true
            }
        }
    }
}