import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: trayIcon
    implicitWidth: 20
    implicitHeight: 20
    property bool active: visible

    property bool obsConnected: ObsStats.obsConnected
    property bool recording: ObsStats.recording
    property bool paused: ObsStats.paused
    property bool sharingDetected: ScreenShareStats.extraSharing
    property real sharePulsePhase: 0

    property color idleColor: Theme.barBotDim
    property color recordingColor: "#ff3b30"
    property color pausedColor: "#e8a33d"

    property real pulsePhase: 0
    property real rotation: 0

    property string venvPython: Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-venv/bin/python"
    property string controlScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-control.py"

    opacity: paused ? 0.9 : recording ? (0.7 + 0.3 * Math.sin(pulsePhase)) : 0.45

    NumberAnimation on pulsePhase {
        running: trayIcon.active && trayIcon.recording && !trayIcon.paused
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 900
    }

    //Slow blade rotation only while actively recording - reads as "live", stops dead on pause
    NumberAnimation on rotation {
        running: trayIcon.active && trayIcon.recording && !trayIcon.paused
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 8000
    }

    NumberAnimation on sharePulsePhase {
        running: trayIcon.active && trayIcon.sharingDetected
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 1200
    }

    Process {
        id: controlProcess
    }

    function runControl(action) {
        controlProcess.running = false
        controlProcess.command = [trayIcon.venvPython, trayIcon.controlScript, action]
        controlProcess.running = true
    }

    function toggleRecording() {
        if (trayIcon.recording) runControl("stop")
        else runControl("start")
    }

    function togglePause() {
        runControl("toggle-pause")
    }

    function openOptionsMenu() {
        RecordingOptionsBridge.open()
    }

    IpcHandler {
        target: "recording"

        function togglePause(): void { trayIcon.togglePause() }
        function toggleRecording(): void { trayIcon.toggleRecording() }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) trayIcon.openOptionsMenu()
            else trayIcon.toggleRecording()
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height, cx = w / 2, cy = h / 2

            var color = trayIcon.paused ? trayIcon.pausedColor : trayIcon.recording ? trayIcon.recordingColor : trayIcon.idleColor

            ctx.strokeStyle = color
            ctx.lineWidth = 1.3
            ctx.lineCap = "round"

            //Outer ring, dashed
            ctx.setLineDash([3, 2])
            ctx.beginPath()
            ctx.arc(cx, cy, Math.min(w, h) * 0.42, 0, Math.PI * 2)
            ctx.stroke()
            ctx.setLineDash([])

            //Six aperture-blade lines (classic camera-iris geometry), rotating as a group while recording
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(trayIcon.rotation)
            ctx.translate(-cx, -cy)

            var s = Math.min(w, h) / 24      //scale factor from a 24x24 reference grid
            function pt(x, y) { return { x: x * s + (w - 24 * s) / 2, y: y * s + (h - 24 * s) / 2 } }

            var lines = [
                [[14.31, 8], [20.05, 17.94]],
                [[9.69, 8], [21.17, 8]],
                [[7.38, 12], [13.12, 2.06]],
                [[9.69, 16], [3.95, 6.06]],
                [[14.31, 16], [2.83, 16]],
                [[16.62, 12], [10.88, 21.94]]
            ]
            ctx.lineWidth = 1.1
            for (var i = 0; i < lines.length; i++) {
                var a = pt(lines[i][0][0], lines[i][0][1])
                var b = pt(lines[i][1][0], lines[i][1][1])
                ctx.beginPath()
                ctx.moveTo(a.x, a.y)
                ctx.lineTo(b.x, b.y)
                ctx.stroke()
            }
            ctx.restore()
        }
    }

    Rectangle {
        id: shareBadge
        width: 6
        height: 6
        radius: 3
        color: "#29b6f6"
        visible: trayIcon.sharingDetected
        opacity: 0.6 + 0.4 * Math.sin(trayIcon.sharePulsePhase)
        anchors.top: parent.top
        anchors.right: parent.right
    }

    onRecordingChanged: canvas.requestPaint()
    onPausedChanged: canvas.requestPaint()
    onRotationChanged: canvas.requestPaint()
    onObsConnectedChanged: canvas.requestPaint()
    onIdleColorChanged: canvas.requestPaint()
}