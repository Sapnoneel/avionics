import QtQuick
import Quickshell

//--- BAR TOOLTIP ------------------------------------------------------------
//Own popup window to the right of the bar (a QtQuick.Controls ToolTip is clipped to the 40px bar window and wraps per letter)
//Usage: BarTooltip { target: someItem; text: "..."; hovered: mouse.containsMouse }
PopupWindow {
    id: tip

    required property Item target
    property string text: ""
    property bool hovered: false        //bind to a MouseArea's containsMouse
    property int delay: 350             //ms before showing
    property int gap: 15                //px between the icon and the tooltip
    property bool shown: false          //logical state, the window can't fade itself

    function hide() { showTimer.stop(); shown = false }

    onHoveredChanged: {
        if (hovered) showTimer.restart()
        else hide()
    }

    Timer {
        id: showTimer
        interval: tip.delay
        onTriggered: tip.shown = tip.hovered
    }

    anchor.item: target
    anchor.edges: Edges.Right
    anchor.gravity: Edges.Right
    anchor.rect.x: 0
    anchor.rect.y: 0
    anchor.rect.width: target.width + tip.gap
    anchor.rect.height: target.height

    color: "transparent"
    visible: shown || bg.opacity > 0.01
    implicitWidth: label.implicitWidth + 20
    implicitHeight: label.implicitHeight + 12

    Rectangle {
        id: bg
        anchors.fill: parent
        color: Theme.hudBg
        border.width: 1
        border.color: Theme.hud
        opacity: tip.shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 120 }
        }

        Text {
            id: label
            anchors.centerIn: parent
            text: tip.text
            color: Theme.hudText
            font.pixelSize: 11
            font.family: "JetBrainsMono Nerd Font"
        }
    }
}