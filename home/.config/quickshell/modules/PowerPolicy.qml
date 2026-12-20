import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

//Re-applies the idle policy (hypridle config) at startup and whateverthe power source changes
//The actual idle handling stays in hypridle, so it keeps working if Quickshell is down
Scope {
    id: pp

    readonly property bool onBattery: UPower.onBattery
    readonly property string tool: (Quickshell.env("HOME") || "") + "/.local/bin/rice-power"

    onOnBatteryChanged: debounce.restart()
    Component.onCompleted: debounce.restart()

    Timer {
        id: debounce
        interval: 800
        onTriggered: {
            proc.running = false
            proc.command = [pp.tool, "apply"]
            proc.running = true
        }
    }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: if (text.length > 0) console.log("rice-power:", text.trim())
        }
    }

    IpcHandler {
        target: "power"
        function apply(): void { debounce.restart() }
    }
}