import QtQuick

//Label + [ - value + ] stepper (same look as the clock settings stepper)
//Hover fades, press shows a stronger fill
Item {
    id: sp
    property string label: ""
    property string valueText: ""
    property string minusText: "-"
    property string plusText: "+"
    signal minus()
    signal plus()
    height: 50

    //transparent in the surface hue, so fades don't pass through black
    readonly property color clear: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0)

    Text {
        text: sp.label
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }
    Rectangle {
        y: 16
        width: parent.width
        height: 32
        color: Theme.field
        border.color: Theme.border
        border.width: 1

        Rectangle {
            width: 30
            height: parent.height
            color: minusMouse.pressed ? Theme.border : (minusMouse.containsMouse ? Theme.surface : sp.clear)
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Text {
                anchors.centerIn: parent
                text: sp.minusText
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
            }
            MouseArea {
                id: minusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sp.minus()
            }
        }
        Text {
            anchors.centerIn: parent
            text: sp.valueText
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 13
        }
        Rectangle {
            anchors.right: parent.right
            width: 30
            height: parent.height
            color: plusMouse.pressed ? Theme.border : (plusMouse.containsMouse ? Theme.surface : sp.clear)
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Text {
                anchors.centerIn: parent
                text: sp.plusText
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
            }
            MouseArea {
                id: plusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sp.plus()
            }
        }
    }
}