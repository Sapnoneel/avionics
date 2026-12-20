import QtQuick
import Quickshell
import Quickshell.Io

//--- CHEATSHEET CONTROLLER -----------------------------------------------
//Non-visual host, same role as ClipboardController
//  qs ipc call cheatsheet toggle|open|close|status
Scope {
    Component.onCompleted: {
        CheatsheetBridge.started = true
        CheatsheetBridge.refresh()
    }

    IpcHandler {
        target: "cheatsheet"

        function toggle(): void { CheatsheetBridge.toggle() }
        function open(): void { CheatsheetBridge.open() }
        function close(): void { CheatsheetBridge.close() }
        function status(): string {
            return "visible=" + CheatsheetBridge.panelVisible
                + " groups=" + CheatsheetBridge.groups.length
                + " error=" + CheatsheetBridge.error
        }
    }
}