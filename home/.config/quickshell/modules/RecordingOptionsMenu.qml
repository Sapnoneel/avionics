import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: menu

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: RecordingOptionsBridge.menuVisible

    IpcHandler {
        target: "recordingoptions"

        function toggle(): void { RecordingOptionsBridge.toggle() }
        function open():   void { RecordingOptionsBridge.open() }
        function close():  void { RecordingOptionsBridge.close() }
    }

    property string venvPython: Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-venv/bin/python"
    property string controlScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/obs-control.py"

    property bool desktopMuted: false
    property bool micMuted: false
    property bool cameraPresent: false
    property bool statusLoaded: false

    property int countdownSeconds: 0     //selected pre-start delay, 0 = instant
    property int countdownRemaining: 0   //ticks down once counting starts
    property bool counting: false

    property string clockText: ""

    Timer {
        interval: 1000
        running: menu.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: menu.clockText = Qt.formatTime(new Date(), "HH:mm:ss")
    }

    //One-shot action calls - buffered whole-output read, not line-streamed, since obs-control.py exists after one action
    //(see obsws-python's own traceback-noise gotcha - only the last non-empty line matters)
    Process {
        id: actionProcess
        stdout: StdioCollector {
            onStreamFinished: menu.handleActionResult(this.text)
        }
    }

    function runControl(action) {
        actionProcess.running = false
        actionProcess.command = [menu.venvPython, menu.controlScript, action]
        actionProcess.running = true
    }

    function handleActionResult(output) {
        var lines = output.trim().split("\n")
        var last = lines[lines.length - 1]
        menu.parseStatusLine(last)
    }

    function parseStatusLine(line) {
        if (line.startsWith("STATUS|")) {
            var parts = line.split("|")
            for (var i = 1; i < parts.length; i++) {
                var kv = parts[i].split("=")
                if (kv[0] === "desktop-muted") menu.desktopMuted = (kv[1] === "1")
                else if (kv[0] === "mic-muted") menu.micMuted = (kv[1] === "1")
                else if (kv[0] === "camera-present") menu.cameraPresent = (kv[1] === "1")
            }
            menu.statusLoaded = true
        } else if (line.startsWith("OK|desktop-muted|")) {
            menu.desktopMuted = (line.split("|")[2] === "1")
        } else if (line.startsWith("OK|mic-muted|")) {
            menu.micMuted = (line.split("|")[2] === "1")
        } else if (line === "OK|webcam-added") {
            menu.cameraPresent = true
        } else if (line === "OK|webcam-removed") {
            menu.cameraPresent = false
        }
        //ERR| lines intentionally fall through silently for now - status just won't update
    }

    onVisibleChanged: {
        if (visible) {
            menu.statusLoaded = false
            menu.counting = false
            menu.runControl("status")
        }
    }

    function adjustCountdown(delta) {
        var next = menu.countdownSeconds + delta
        if (next < 0) next = 0
        if (next > 60) next = 60
        menu.countdownSeconds = next
    }

    function beginStart() {
        if (menu.countdownSeconds === 0) {
            menu.runControl("start")
            RecordingOptionsBridge.close()
            return
        }
        menu.countdownRemaining = menu.countdownSeconds
        menu.counting = true
        countdownTimer.start()
    }

    Timer {
        id: countdownTimer
        interval: 1000
        repeat: true
        onTriggered: {
            menu.countdownRemaining -= 1
            if (menu.countdownRemaining <= 0) {
                countdownTimer.stop()
                menu.runControl("start")
                RecordingOptionsBridge.close()
            }
        }
    }

    function cancelCountdown() {
        countdownTimer.stop()
        menu.counting = false
    }

    Rectangle {
        anchors.fill: parent
        color: "#cc000000"

        RecordingHUDBackdrop {
            anchors.fill: parent
        }

        //Scanline sweep
        Rectangle {
            id: scanline
            width: parent.width
            height: 40
            y: -height
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#00cfd4d8" }
                GradientStop { position: 0.5; color: "#12cfd4d8" }
                GradientStop { position: 1.0; color: "#00cfd4d8" }
            }
            NumberAnimation on y {
                running: menu.visible
                loops: Animation.Infinite
                from: -scanline.height
                to: menu.height
                duration: 6000
            }
        }

        RecordingHUDFrame {
            width: 900
            height: 420
            anchors.centerIn: parent
        }

        //Corner telemetry
        Text {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 24
            text: "REC-CTL // " + (menu.counting ? "COUNTDOWN" : "STANDBY")
            color: Theme.inkMuted
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 24
            text: menu.clockText
            color: Theme.inkMuted
            font.pixelSize: 12
            font.family: "monospace"
        }

        Column {
            anchors.centerIn: parent
            spacing: 20

            Text {
                text: "RECORDING OPTIONS"
                color: "white"
                font.pixelSize: 24
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                text: "Loading..."
                color: "#888888"
                font.pixelSize: 14
                visible: !menu.statusLoaded
                anchors.horizontalCenter: parent.horizontalCenter
            }

            //Countdown-in-progress view
            Column {
                visible: menu.counting
                spacing: 10
                anchors.horizontalCenter: parent.horizontalCenter

                Text {
                    text: "Starting in " + menu.countdownRemaining + "..."
                    color: "#ff3b30"
                    font.pixelSize: 32
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "Esc to cancel"
                    color: "#aaaaaa"
                    font.pixelSize: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            //Normal options view
            Column {
                visible: menu.statusLoaded && !menu.counting
                spacing: 20
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    spacing: 30
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        text: "[" + (menu.desktopMuted ? " " : "X") + "] Desktop Audio"
                        color: "white"
                        font.pixelSize: 18
                        MouseArea { anchors.fill: parent; onClicked: menu.runControl("toggle-mute-desktop") }
                    }
                    Text {
                        text: "[" + (menu.micMuted ? " " : "X") + "] Mic"
                        color: "white"
                        font.pixelSize: 18
                        MouseArea { anchors.fill: parent; onClicked: menu.runControl("toggle-mute-mic") }
                    }
                    Text {
                        text: menu.cameraPresent ? "[Remove Webcam]" : "[Add Webcam]"
                        color : "white"
                        font.pixelSize: 18
                        MouseArea {
                            anchors.fill: parent
                            onClicked: menu.runControl(menu.cameraPresent ? "remove-webcam" : "add-webcam")
                        }
                    }
                }

                Row {
                    spacing: 16
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        text: "-"
                        color: "white"
                        font.pixelSize: 20
                        MouseArea { anchors.fill: parent; onClicked: menu.adjustCountdown(-5) }
                    }
                    Text {
                        text: "Start delay: " + (menu.countdownSeconds === 0 ? "instant" : menu.countdownSeconds + "s")
                        color: "white"
                        font.pixelSize: 18
                    }
                    Text {
                        text: "+"
                        color: "white"
                        font.pixelSize: 20
                        MouseArea { anchors.fill: parent; onClicked: menu.adjustCountdown(5) }
                    }
                }

                Text {
                    text: "[ START RECORDING ]"
                    color: "#ff3b30"
                    font.pixelSize: 22
                    anchors.horizontalCenter: parent.horizontalCenter
                    MouseArea { anchors.fill: parent; onClicked: menu.beginStart() }
                }

                Text {
                    text: "Esc to cancel"
                    color: "#aaaaaa"
                    font.pixelSize: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        focus: menu.visible
        Keys.onEscapePressed: {
            if (menu.counting) menu.cancelCountdown()
            else RecordingOptionsBridge.close()
        }
    }
}