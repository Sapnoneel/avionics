import QtQuick
import Quickshell
import Quickshell.Io
import "."

//--- VOLUME OSD -------------------------------
//Top-center floating window, shows on any real volume/mute change, auto-hides
//Placeholder Rectangle+Text stands in for the particle disintegrator - Pass 2 swaps here (done)
PanelWindow {
    id: osd

    //Anchoring ONLY top (no left/right) should auto-center horizontally on Wayland layer-shell - VERIFICATION required
    anchors {
        top: true
    }
    margins.top: 30
    exclusiveZone: 0     //comes above any active window, not changing the window size when it appears/disppears

    implicitWidth: 300
    implicitHeight: 50

    color: "transparent"
    //"shown" is the logical state; the window stays mapped until the fade-out finsihes
    property bool shown: false
    visible: shown || bg.opacity > 0.01
    readonly property real slideOffset: 8         //px it slides down from the top edge

    //Guards against VolumeStats' very first emitted value (on shell startup) popping the OSD open unwanted
    property bool ready: false
    Timer {
        interval: 500
        running: true
        repeat: false
        onTriggered: osd.ready = true
    }

    property bool dragging: false
    property bool hovering: false

    //Auto-hide - restarts on every real change, hides 1.5s after the last one settles
    Timer {
        id: hideTimer
        interval: 1500
        repeat: false
        onTriggered: osd.shown = false
    }

    Connections {
        target: VolumeStats
        function onVolumePercentChanged() {
            if (!osd.ready) return;
            osd.shown = true;
            if (!osd.hovering) hideTimer.restart();
        }
        function onIsMutedChanged() {
            if (!osd.ready) return;
            osd.shown = true;
            if (!osd.hovering) hideTimer.restart();
        }
    }

    //--- LIVE VOLUME-SET PROCESS - restart pattern, have to test under real drag ---------------------
    Process {
        id: setVolProc
        running: false
    }
    function sendVolume(percent) {
        let frac = (percent / 100).toFixed(3);
        setVolProc.command = ["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", frac];
        setVolProc.running = false;
        setVolProc.running = true;
    }

    //--- UNMUTE-ON-INTERACTION - explicit "0" argument ------------------------------------------------
    Process {
        id: unmuteProc
        running: false
    }
    function unmuteIfNeeded() {
        if (!VolumeStats.isMuted) return;
        unmuteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"];
        unmuteProc.running = false;
        unmuteProc.running = true;
    }

    property real dragFraction: 0

    //Throttles real wpctl calls to ~70ms apart while actively dragging - visual still tracks the cursor every frame regardless
    Timer {
        id: throttle
        interval: 70
        repeat: true
        running: osd.dragging
        onTriggered: osd.sendVolume(Math.round(osd.dragFraction * 100))
    }

    //--- PARTICLESLIDER - Pass 2.5 replaces this entirely with the particle slider (done) -------------------------------
    Rectangle {
        id: bg
        anchors.fill: parent
        color: Theme.barBg
        radius: 8

        //fade + slide down from the top edge
        opacity: osd.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: osd.shown ? Theme.curveOut : Theme.curveIn
            }
        }
        transform: Translate {
            y: osd.shown ? 0 : -osd.slideOffset
            Behavior on y {
                NumberAnimation {
                    duration: Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: osd.shown ? Theme.curveOut : Theme.curveIn
                }
            }
        }

        ParticleSlider {
            id: slider
            anchors.fill: parent
            fraction: osd.dragging ? osd.dragFraction : VolumeStats.volumePercent / 100
            muted: !osd.dragging && VolumeStats.isMuted
            active: osd.visible
            instant: osd.dragging
        }

        DotText {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 8
            text: VolumeStats.isMuted && !osd.dragging ? "MUTE" : Math.round((osd.dragging ? osd.dragFraction * 100 : VolumeStats.volumePercent)) + "%"
            dotColor: Theme.textMain
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: osd.shown             //doesn't grab input while fading out

            onEntered: {
                osd.hovering = true;
                hideTimer.stop();
            }
            onExited: {
                osd.hovering = false;
                hideTimer.restart();
            }

            function fractionFromX(mx) {
                let usable = width - slider.padX * 2;
                let f = (mx - slider.padX) / usable;
                return Math.max(0, Math.min(1, f));
            }

            onPressed: mouse => {
                osd.dragging = true;
                osd.dragFraction = fractionFromX(mouse.x);
                osd.unmuteIfNeeded();
                osd.sendVolume(Math.round(osd.dragFraction * 100));
            }
            onPositionChanged: mouse => {
                if (osd.dragging) {
                    osd.dragFraction = fractionFromX(mouse.x);
                }
            }
            onReleased: {
                osd.dragging = false;
                osd.sendVolume(Math.round(osd.dragFraction * 100));    //final commit, don't rely on throttle timing
                hideTimer.restart();
            }

            onWheel: wheel => {
                let step = 5;
                let current = VolumeStats.volumePercent;
                let next = Math.max(0, Math.min(100, wheel.angleDelta.y > 0 ? current + step : current - step));
                osd.unmuteIfNeeded();
                osd.sendVolume(next);
                hideTimer.restart();
            }
        }
    }
}