pragma Singleton
import Quickshell
import QtQuick

//--- STOPWATCH STATE ---------------------------------------------------------
//In-memory stopwatch; keeps running while the panel is closed
//Elapsed time is derived from timestamps, so it never drifts
Singleton {
    id: root

    property bool running: false
    property real startMs: 0        //epoch ms when the current run began
    property real accMs: 0          //elapsed before the current run
    property var laps: []           //[{ n, total, split }] oldest first
    property real nowMs: Date.now()
    property bool fast: false       //true while the view is visible (smooth centiseconds)

    readonly property real elapsedMs: running ? accMs + (nowMs - startMs) : accMs

    function start() {
        if (running) return;
        nowMs = Date.now();
        startMs = nowMs;
        running = true;
    }

    function stop() {
        if (!running) return;
        nowMs = Date.now();
        accMs += nowMs - startMs;
        running = false;
    }

    function toggle() {
        if (running) stop();
        else start();
    }

    function lap() {
        if(!running) return;
        nowMs = Date.now();
        const total = accMs + (nowMs - startMs);
        const prev = laps.length > 0 ? laps[laps.length - 1].total : 0;
        const l = laps.slice();
        l.push({ n: l.length + 1, total: total, split: total - prev });
        laps = l;
    }

    function reset() {
        running = false;
        accMs = 0;
        startMs = 0;
        laps = [];
    }

    Timer {
        interval: root.fast ? 50 : 1000
        running: root.running
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }
}