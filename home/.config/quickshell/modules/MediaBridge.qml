pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

//--- MEDIA BRIDGE ------------------------------------------------------------------------------------
//Shared state for the now bar: current MPRIS player = user-picked (chip click) > a playing one > the first listed
Singleton {
    id: root

    property bool started: false
    property bool panelVisible: false
    property real anchorY: 540               //bar-window y of the Cava widget that was clicked (panel centers on it)
    property var forced: null                //player picked with the chip; reset when the panel closes

    readonly property var players: Mpris.players.values
    readonly property var player: {
        var list = root.players
        if (root.forced && list.indexOf(root.forced) >= 0) return root.forced
        for (var i = 0; i < list.length; i++)
            if (list[i].isPlaying) return list[i]
        return list.length > 0 ? list[0] : null
    }

    function open() { panelVisible = true }
    function close() { panelVisible = false; forced = null }
    function toggle() { if (panelVisible) close(); else open() }
    function toggleAt(y) {
        if (panelVisible) { close(); return }
        anchorY = y
        open()
    }
    function cycle() {
        var list = players
        if (list.length < 2) return
        forced = list[(list.indexOf(player) + 1) % list.length]
    }
}