import QtQuick

//--- HUD BUTTON ---------------------------------------------------------
//Shared button/chip: hover fade, press squish; Replaces the copy-pasted Btn/Chip components
//primary / active = filled look, danger = hot border + text, dim = disabled
Rectangle {
    id: b

    property string label: ""
    property bool primary: false
    property bool active: false
    property bool danger: false
    property bool dim: false
    property int fontSize: 12
    property real letterSpacing: 1
    signal clicked()

    readonly property bool filled: primary || active
    readonly property bool hot: mouse.containsMouse && !dim
    //transparent in the surface hue, so color fades don't pass through black
    readonly property color clear: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0)

    width: 96
    height: 30
    opacity: dim ? 0.35 : 1
    scale: (mouse.pressed && !dim) ? Theme.pressScale : 1
    color: filled ? (hot ? Qt.lighter(Theme.textMain, 1.15) : Theme.textMain) : (hot ? Theme.surface : clear)
    border.width: 1
    border.color: danger ? Theme.hudHot : (filled ? Theme.textMain : Theme.border)

    Behavior on color { ColorAnimation { duration: Theme.durFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.durFast } }
    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.durFast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveOut
        }
    }

    Text {
        anchors.centerIn: parent
        text: b.label
        color: b.filled ? Theme.barBg : (b.danger ? Theme.hudHot : Theme.textMain)
        font.family: "monospace"
        font.pixelSize: b.fontSize
        font.letterSpacing: b.letterSpacing
        Behavior on color { ColorAnimation { duration: Theme.durFast } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !b.dim
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}