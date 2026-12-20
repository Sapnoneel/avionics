import QtQuick

//--- SLIDE VIEW ------------------------------------------------------
//Wrapper for tab content: fades and slides in/out; stays mapped while fading out
//active = this view is the current one
//dir = side it sits on while inactive (-1 left, 1 right), so views enter/leave in the direction of travel
Item {
    id: sv

    property bool active: false
    property int dir: 1
    property real slide: 18

    visible: active || opacity > 0.01
    opacity: active ? 1 : 0

    transform: Translate {
        x: sv.active ? 0 : sv.dir * sv.slide
        Behavior on x {
            NumberAnimation {
                duration: sv.active ? Theme.durPage : Theme.durFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: sv.active ? Theme.curveOut : Theme.curveIn
            }
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: sv.active ? Theme.durPage : Theme.durFast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: sv.active ? Theme.curveOut : Theme.curveIn
        }
    }
}