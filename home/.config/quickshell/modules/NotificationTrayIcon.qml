import QtQuick

Item {
    id: trayIcon
    implicitWidth: 20
    implicitHeight: 20
    property bool active: visible

    property bool hasUnread: NotificationsBridge.hasUnread
    property bool hasUrgent: NotificationsBridge.hasUrgent
    property bool dnd: NotificationsBridge.dnd
    property bool glitching: false
    property real pulsePhase: 0

    property color idleColor: Theme.barBotDim
    property color activeColor: Theme.hud
    property color urgentColor: Theme.hudHot
    property color glitchColor: "#ffffff"

    opacity: glitching ? 1.0 : (hasUnread ? 0.7 + 0.3 * Math.sin(pulsePhase) : 0.5 + 0.15 * Math.sin(pulsePhase))

    NumberAnimation on pulsePhase {
        running: trayIcon.active
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: trayIcon.hasUnread ? 1200 : 2200
    }

    Item {
        id: visual
        anchors.fill: parent
        transform: Translate { id: jitter; x: 0 }

        Canvas {
            id: canvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width, h = height, cx = w / 2

                var p1 = { x: cx, y: h * 0.12 }
                var p2 = { x: w * 0.12, y: h * 0.88 }
                var p3 = { x: w * 0.88, y: h * 0.88 }

                var strokeColor = trayIcon.glitching ? trayIcon.glitchColor : trayIcon.dnd ? Theme.dim : !trayIcon.hasUnread ? trayIcon.idleColor : trayIcon.hasUrgent ? trayIcon.urgentColor : trayIcon.activeColor

                ctx.strokeStyle = strokeColor
                ctx.fillStyle = strokeColor
                ctx.lineWidth = 1.6
                ctx.lineCap = "round"
                ctx.setLineDash(trayIcon.glitching ? [] : [3, 2])

                ctx.beginPath(); ctx.moveTo(p1.x, p1.y); ctx.lineTo(p2.x, p2.y); ctx.stroke()
                ctx.beginPath(); ctx.moveTo(p2.x, p2.y); ctx.lineTo(p3.x, p3.y); ctx.stroke()
                ctx.beginPath(); ctx.moveTo(p3.x, p3.y); ctx.lineTo(p1.x, p1.y); ctx.stroke()

                ctx.setLineDash([])
                ctx.fillRect(cx - 0.8, h * 0.40, 1.6, h * 0.22)
                ctx.fillRect(cx - 0.8, h * 0.68, 1.6, 1.6)

                if (trayIcon.dnd) {
                    ctx.setLineDash([])
                    ctx.lineWidth = 1.6
                    ctx.beginPath(); ctx.moveTo(w * 0.05, h * 0.95); ctx.lineTo(w * 0.95, h * 0.1); ctx.stroke()
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: NotificationsBridge.toggleHistory()
    }

    onHasUnreadChanged: canvas.requestPaint()
    onHasUrgentChanged: canvas.requestPaint()
    onGlitchingChanged: canvas.requestPaint()
    onIdleColorChanged: canvas.requestPaint()
    onActiveColorChanged: canvas.requestPaint()
    onUrgentColorChanged: canvas.requestPaint()
    onDndChanged: canvas.requestPaint()

    property int watchedId: NotificationsBridge.lastReceivedId
    onWatchedIdChanged: if (watchedId !== -1 && !dnd) glitchAnim.restart()

    SequentialAnimation {
        id: glitchAnim
        ScriptAction { script: trayIcon.glitching = true }
        NumberAnimation { target: jitter; property: "x"; from: 0; to: -2; duration: 35 }
        NumberAnimation { target: jitter; property: "x"; from: -2; to: 2; duration: 35 }
        NumberAnimation { target: jitter; property: "x"; from: 2; to: -1; duration: 35 }
        NumberAnimation { target: jitter; property: "x"; from: -1; to: 0; duration: 35 }
        ScriptAction { script: trayIcon.glitching = false }
    }
}