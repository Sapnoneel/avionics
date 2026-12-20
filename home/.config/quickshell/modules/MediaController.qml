import QtQuick
import Quickshell
import Quickshell.Io

//--- MEDIA CONTROLLER ------------------------------------------------------------------------
//Non-visual host, same role as ClipboardController
//  qs ipc call media status|toggle|open|close|playpause|next|previous
Scope {
    Component.onCompleted: MediaBridge.started = true

    IpcHandler {
        target: "media"

        function toggle(): void { MediaBridge.toggle() }
        function open(): void { MediaBridge.open() }
        function close(): void { MediaBridge.close() }
        function playpause(): void { if (MediaBridge.player) MediaBridge.player.togglePlaying() }
        function next(): void { var p = MediaBridge.player; if (p && p.canGoNext) p.next() }
        function previous(): void { var p = MediaBridge.player; if (p && p.canGoPrevious) p.previous() }
        function status(): string {
            var p = MediaBridge.player
            var n = MediaBridge.players.length
            if (!p) return "players=" + n + " (none)"
            return "players=" + n
                + " id=" + p.identity
                + " playing=" + p.isPlaying
                + " state=" + p.playbackState
                + " title=" + p.trackTitle
                + " artist=" + p.trackArtist
                + " len=" + p.length
                + " pos=" + p.position
                + " canSeek=" + p.canSeek
                + " art=" + p.trackArtUrl
        }
    }
}