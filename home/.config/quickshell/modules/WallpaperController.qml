import Quickshell
import Quickshell.Io
import QtQuick

//Hosts the IPC target for the wallpaper switcher and wakes the (lazy) state singleton at launch
Scope {
    Component.onCompleted: WallpaperState.init()

    IpcHandler {
        target: "wallpaper"

        function set(path: string): void { WallpaperState.set(path) }
        function next(): void { WallpaperState.step(1) }
        function prev(): void { WallpaperState.step(-1) }
        function random(): void { WallpaperState.random() }
        function refresh(): void { WallpaperState.refresh() }
        function list(): string {
            return WallpaperState.files.map(function(p) { return WallpaperState.nameOf(p) }).join("\n")
        }
        function status(): string {
            return (WallpaperState.index + 1) + "/" + WallpaperState.files.length + "  " + WallpaperState.current
        }
        function accent(n: string): void { WallpaperState.applyTheme(parseInt(n)) }
        function theme(): string { return WallpaperState.lastApply }
        function transition(name: string): void { WallpaperState.setTransition(name) }
        function pause(): void { WallpaperState.setLivePaused(true) }
        function resume(): void { WallpaperState.setLivePaused(false) }
        function batterypause(on: string): void { WallpaperState.setPauseOnBattery(on === "on") }
        function fullscreenpause(on: string): void { WallpaperState.setPauseOnFullscreen(on === "on") }
        function folder(path: string): void { WallpaperState.setFolder(path) }
    }
}