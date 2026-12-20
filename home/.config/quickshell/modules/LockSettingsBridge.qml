pragma Singleton
import Quickshell
import QtQuick

//Open/close + tab state for the lock & power settings panel (the keybind drives it)
Singleton {
    id: root
    property bool open: false
    property string tab: "lock"         //lock | power

    function openTab(name) {
        tab = name
        open = true
    }

    function toggle() { open = !open }
    function close() { open = false }
}