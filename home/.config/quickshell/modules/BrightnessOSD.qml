import QtQuick
import Quickshell
import Quickshell.Io
import "."

//--- BRIGHTNESS OSD --------------------------------------
//Right-center floating window, shows on real brightness change, fades in/out, auto-hides
PanelWindow {
    id: osd

    //Anchoring ONLY right (no top/bottom) should auto-center verticallly
    anchors {
        right: true
    }
    margins.right: 30
    exclusiveZone: 0

    implicitWidth: 56
    implicitHeight: 340

    color: "transparent"

    //"shown" is the logical state; the window itself stays visible until the fade-out finishes
    property bool shown: false
    visible: shown || bg.opacity > 0.01

    //Guards against BrightnessStats' first value at shell startup popping the OSD open
    property bool ready: false
    Timer {
        interval: 500
        running: true
        repeat: false
        onTriggered: osd.ready = true
    }

    property bool hovering: false
    property bool dragging: false
    property real dragFraction: 0
    readonly property real iconAreaHeight: 52     //empty top area reserved for the viewfinder icon
    readonly property real slideOffset: 8         //px the OSD slides in from the right edge (0 = no slide)

    Timer {
        id: hideTimer
        interval: 1500
        repeat: false
        onTriggered: osd.shown = false
    }

    Connections {
        target: BrightnessStats
        function onBrightnessPercentChanged() {
            if (!osd.ready) return;
            osd.shown = true;
            if (!osd.hovering) hideTimer.restart();
        }
    }

    //--- LIVE BRIGHTNESS-SET PROCESS - same -e4 -n2 curve as the hotkeys --------------------------------
    Process {
        id: setBrightProc
        running: false
    }
    function sendBrightness(percent) {
        setBrightProc.command = ["brightnessctl", "-e4", "-n2", "set", Math.round(percent) + "%"];
        setBrightProc.running = false;
        setBrightProc.running = true;
    }

    //Throttles real calls to ~70ms apart while dragging - the visual still tracks the cursor every frame
    Timer {
        id: throttle
        interval: 70
        repeat: true
        running: osd.dragging
        onTriggered: osd.sendBrightness(osd.dragFraction * 100)
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        color: Theme.barBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        radius: 8

        //Fade + slide - quicker in than out
        opacity: osd.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: osd.shown ? Theme.curveOut : Theme.curveIn
            }
        }
        transform: Translate {
            x: osd.shown ? 0 : osd.slideOffset
            Behavior on x {
                NumberAnimation {
                    duration: Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: osd.shown ? Theme.curveOut : Theme.curveIn
                }
            }
        }

        LineSlider {
            id: slider
            anchors.top: parent.top
            anchors.topMargin: osd.iconAreaHeight
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            fraction: osd.dragging ? osd.dragFraction : BrightnessStats.brightnessPercent / 100
            instant: osd.dragging
            active: osd.shown
        }

        BrightnessIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (osd.iconAreaHeight - height) / 2 + 2
            fraction: slider.animatedFraction
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: osd.shown          //doesn't grab input while fading out

            onEntered: {
                osd.hovering = true;
                hideTimer.stop();
            }
            onExited: {
                osd.hovering = false;
                hideTimer.restart();
            }

            //Curosr y -> fraction, mapped to the actual line area (bottom = 0, top = 1)
            function fractionFromY(my) {
                let top = osd.iconAreaHeight + slider.padY;
                let usable = height - top - slider.padY;
                let f = 1 - (my - top) / usable;
                return Math.max(0, Math.min(1, f));
            }

            onPressed: mouse => {
                if (mouse.y < osd.iconAreaHeight) {            //ignore the icon area
                    mouse.accepted = false;
                    return;
                }
                osd.dragging = true;
                osd.dragFraction = fractionFromY(mouse.y);
                osd.sendBrightness(osd.dragFraction * 100);
            }
            onPositionChanged: mouse => {
                if (osd.dragging) osd.dragFraction = fractionFromY(mouse.y);
            }
            onReleased: {
                if (!osd.dragging) return;
                osd.dragging = false;
                osd.sendBrightness(osd.dragFraction * 100);               //final commit, doesn't rely on throttle timing
                hideTimer.restart();
            }

            onWheel: wheel => {
                let step = 5;
                let current = BrightnessStats.brightnessPercent;
                let next = Math.max(0, Math.min(100, wheel.angleDelta.y > 0 ? current + step : current - step));
                osd.sendBrightness(next);
                hideTimer.restart();
            }
        }
    }
}