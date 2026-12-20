import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property string captureScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/screenshot-capture.sh"

    function start(mode) {
        if (ScreenshotBridge.phase === "capturing" || ScreenshotBridge.phase === "selecting" || ScreenshotBridge.phase === "ready") return    //ignore double keypress
        ScreenshotBridge.phase = "capturing"
        ScreenshotBridge.mode = mode
        ScreenshotBridge.errorText = ""
        ScreenshotBridge.shotPath = ""
        ScreenshotBridge.cropX = 0
        ScreenshotBridge.cropY = 0
        ScreenshotBridge.cropW = 0
        ScreenshotBridge.cropH = 0

        //region uses a full-monitor freeze-frame; the crop happens in the selector (next step)
        var scriptMode = (mode === "region") ? "frame" : (mode === "window" ? "window" : "full")

        captureProcess.running = false
        captureProcess.command = [root.captureScript, scriptMode]
        captureProcess.running = true
        watchdog.restart()
    }

    function handleResult(output) {
        watchdog.stop()
        var lines = output.trim().split("\n")
        var parts = lines[lines.length - 1].split("|")
        if (parts[0] === "SHOT_OK") {
            ScreenshotBridge.shotPath = parts[2]
            ScreenshotBridge.phase = (ScreenshotBridge.mode === "region") ? "selecting" : "ready"
        } else {
            ScreenshotBridge.errorText = parts[1] || "no output from capture script"
            ScreenshotBridge.phase = "error"
        }
    }

    //Safety net: a failed spawn or hang script must never leave phase stuck on "capturing"
    Timer {
        id: watchdog
        interval: 50000
        onTriggered: {
            if (ScreenshotBridge.phase === "capturing") {
                ScreenshotBridge.errorText = "capture timed out or failed to start"
                ScreenshotBridge.phase = "error"
            }
        }
    }

    Process {
        id: captureProcess
        stdout: StdioCollector {
            onStreamFinished: root.handleResult(this.text)
        }
    }

    IpcHandler {
        target: "screenshot"

        function region():       void { root.start("region") }
        function fullscreen():   void { root.start("fullscreen") }
        function activewindow(): void { root.start("window") }
        function status(): string {
            return ScreenshotBridge.phase + "|" + ScreenshotBridge.mode + "|" + ScreenshotBridge.shotPath + "|" + ScreenshotBridge.errorText + ScreenshotBridge.cropX + "," + ScreenshotBridge.cropY + "," + ScreenshotBridge.cropW + "," + ScreenshotBridge.cropH
        }
        function cancel(): void { ScreenshotBridge.cancel() }
    }
}