import QtQuick
import Quickshell
import Quickshell.Io

//--- OVERVIEW CONTROLLER ----------------------------------------------------------------
//Non-visual host, same role as the other controllers
//  qs ipc call overview toggle|open|close|status
Scope {
    Component.onCompleted: OverviewBridge.started = true

    IpcHandler {
        target: "overview"

        function toggle(): void { OverviewBridge.toggle() }
        function open(): void { OverviewBridge.open() }
        function close(): void { OverviewBridge.close() }
        function status(): string {
            return "visible=" + OverviewBridge.panelVisible + " windows=" + OverviewBridge.windows.length
        }
    }
}