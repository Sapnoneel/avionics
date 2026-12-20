import QtQuick
import Quickshell
import Quickshell.Io

//--- CLIPBOARD CONTROLLER ------------------------------------------------------
//Non-visual host (same role as Screenshot Controller): starts the bridge at shell launch and exposes the IPC target
//  qs ipc call clipboard toggle|open|close|refresh|status
//  qs ipc call clipboard paste <id|pin-name>
Scope {
    Component.onCompleted: ClipboardBridge.started = true

    IpcHandler {
        target: "clipboard"

        function toggle(): void { ClipboardBridge.toggle() }
        function open(): void { ClipboardBridge.open() }
        function close(): void { ClipboardBridge.close() }
        function refresh(): void { ClipboardBridge.refresh() }
        function paste(ref: string): void { ClipboardBridge.pasteEntry(ref) }
        function status(): string {
            return "visible=" + ClipboardBridge.panelVisible
                + " history=" +ClipboardBridge.history.length
                + " pins=" + ClipboardBridge.pins.length
                + " private=" + ClipboardBridge.privateMode
                + " target=" + ClipboardBridge.targetClass
        }
    }
}