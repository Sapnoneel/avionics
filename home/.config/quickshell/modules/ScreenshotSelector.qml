import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: sel

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: ScreenshotBridge.phase === "selecting"

    property color lineColor: "#cfd4d8"
    property color dimColor: "#99000000"

    property bool dragging: false
    property real startX: 0
    property real startY: 0
    property real curX: 0
    property real curY: 0

    //normalized selection rect; zero-sized when nothing is being dragged
    property real selX: dragging ? Math.min(startX, curX) : 0
    property real selY: dragging ? Math.min(startY, curY) : 0
    property real selW: dragging ? Math.abs(curX - startX) : 0
    property real selH: dragging ? Math.abs(curY - startY) : 0

    property string clockText: ""

    onVisibleChanged: { if (!visible) sel.dragging = false }

    Timer {
        interval: 1000
        running: sel.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: sel.clockText = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm:ss")
    }

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    //view coordinates -> image pixels (ratio is 1 at scale 1, kept for safety)
    function finish(x, y, w, h) {
        var rx = frame.implicitWidth > 0 ? frame.implicitWidth / root.width : 1
        var ry = frame.implicitHeight > 0 ? frame.implicitHeight / root.height : 1
        ScreenshotBridge.confirmRegion(Math.round(x * rx), Math.round(y * ry), Math.round(w * rx), Math.round(h * ry))
    }

    Item {
        id: root
        anchors.fill: parent
        focus: sel.visible
        Keys.onEscapePressed: ScreenshotBridge.cancel()

        //frozen frame, exactly covering the screen
        Image {
            id: frame
            anchors.fill: parent
            source: ScreenshotBridge.shotPath !== "" ? "file://" + ScreenshotBridge.shotPath : ""
            cache: false
            asynchronous: false
            fillMode: Image.Stretch
        }

        //dim everywhere except the selection (top / bottom / left / right)
        Rectangle { x: 0; y: 0; width: root.width; height: sel.selY; color: sel.dimColor }
        Rectangle {
            x: 0; y: sel.selY + sel.selH
            width: root.width; height: root.height - (sel.selY + sel.selH)
            color: sel.dimColor
        }
        Rectangle { x: 0; y: sel.selY; width: sel.selX; height: sel.selH; color:sel.dimColor }
        Rectangle {
            x: sel.selX + sel.selW; y: sel.selY
            width: root.width - (sel.selX + sel.selW); height: sel.selH
            color: sel.dimColor
        }

        //idle crosshair
        Rectangle {
            visible: area.containsMouse && !sel.dragging
            x: area.mouseX; y: 0; width: 1; height: root.height
            color: sel.lineColor; opacity: 0.35
        }
        Rectangle {
            visible: area.containsMouse && !sel.dragging
            x: 0; y: area.mouseY; width: root.width; height: 1
            color: sel.lineColor; opacity: 0.35
        }

        //viewfinder: thin border + 4 corner brackets
        Item {
            id: box
            visible: sel.dragging
            x: sel.selX; y: sel.selY; width: sel.selW; height: sel.selH

            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                color: "transparent"
                border.color: "#99000000"
                border.width: 1
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.color: sel.lineColor
                border.width: 1
                opacity: 0.6
            }

            CornerBrackets {
                anchors.fill: parent
                arm: Math.max(0, Math.min(26, width / 3, height / 3))
                bracketColor: sel.lineColor
            }
        }

        //HUD telemetry
        Text {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 24
            text: "SNAP-CTL // " + (sel.dragging ? "TRACKING" : "STANDBY")
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 24
            text: sel.clockText
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 24
            text: "SAVE // " + ScreenshotBridge.saveDirLabel
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 24
            text: "DRAG TO SELECT   ·   ESC / RIGHT-CLICK TO CANCEL"
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor

            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    ScreenshotBridge.cancel()
                    return
                }
                sel.startX = sel.clamp(mouse.x, 0, root.width)
                sel.startY = sel.clamp(mouse.y, 0, root.height)
                sel.curX = sel.startX
                sel.curY = sel.startY
                sel.dragging = true
            }
            onPositionChanged: (mouse) => {
                if (!sel.dragging) return
                sel.curX = sel.clamp(mouse.x, 0, root.width)
                sel.curY = sel.clamp(mouse.y, 0, root.height)
            }
            onReleased: (mouse) => {
                if (!sel.dragging || mouse.button !== Qt.LeftButton) return
                sel.curX = sel.clamp(mouse.x, 0, root.width)
                sel.curY = sel.clamp(mouse.y, 0, root.height)
                var x = Math.min(sel.startX, sel.curX)
                var y = Math.min(sel.startY, sel.curY)
                var w = Math.abs(sel.curX - sel.startX)
                var h = Math.abs(sel.curY - sel.startY)
                sel.dragging = false
                if (w < 8 || h < 8) return                //accidental click, keep selecting
                sel.finish(x, y, w, h)
            }
        }
    }
}