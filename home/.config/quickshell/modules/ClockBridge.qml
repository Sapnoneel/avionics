pragma Singleton
import Quickshell
import QtQuick

//Shared open/close state for the clock popup (bar click and keybind both drives it)
Singleton {
    id: root
    property bool open: false
    property string tab: "calendar"
    property int toolsSub: 0

    function openTab(name) {
        tab = name;
        open = true;
    }

    function toggle() { open = !open }
    function close()  { open = false }

    //open the panel on a given tools sub-tab (0 alarms, 1 timer, 2 stopwatch, 3 pomodoro, 4 countdown)
    function openTool(i) {
        toolsSub = i;
        tab = "tools";
        open = true;
    }

    //bar indicator click: open that tool, or close if it is already showing
    function toggleTool(i) {
        if (open && tab === "tools" && toolsSub === i) {
            open = false;
        } else {
            openTool(i);
        }
    }
}