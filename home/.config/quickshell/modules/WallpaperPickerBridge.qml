pragma Singleton
import Quickshell
import QtQuick

//--- WALLPAPER PICKER STATE ------------------------------------------------------
Singleton {
    property bool open: false
    property string tab: "orbit"       //orbit | transition | palette | live | settings
    property int cursorRaw: 0          //unbounded so the orbit can keep turning in one direction

    function toggle() { open = !open }
    function close() { open = false }
    function openTab(t) {
        tab = t
        open = true
    }
    function mod(a, n) { return n > 0 ? ((a % n) + n) % n : 0 }
}