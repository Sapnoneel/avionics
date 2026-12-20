import QtQuick

//--- TIME INDICATOR (bar) ------------------------------------------------------
//Shows what is running or pinned; several items rotate. Click opens that tool
Item {
    id: root
    width: 34
    height: 34
    visible: items.length > 0

    property real nowMs: Date.now()
    property int idx: 0
    readonly property color accent: Theme.hudHot

    function p2(n) { return (n < 10 ? "0" : "") + n; }

    //seconds -> "mm:ss", or "1h05" from one hour up (fits the narrow bar)
    function fmtClock(sec) {
        sec = Math.max(0, Math.ceil(sec));
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        if (h > 0) return h + "h" + p2(m);
        return p2(m) + ":" + p2(s);
    }

    function fmtSpan(ms) {
        const mins = Math.floor(ms / 60000);
        const d = Math.floor(mins / 1440);
        const h = Math.floor(mins / 60);
        if (d > 0) return d + "D";
        if (h > 0) return h + "H";
        return mins + "M";
    }

    //everything worth showing right now
    readonly property var items: {
        const now = nowMs;
        const nowSec = now / 1000;
        const out = [];

        //soonest running timer / quick reminder
        const ts = TimeBridge.timers;
        let best = null;
        for (let i = 0; i < ts.length; i++) {
            const t = ts[i];
            if (t.state === "running" && t.end > nowSec && (best === null || t.end < best.end)) best = t;
        }
        if (best !== null) {
            out.push({
                label: best.kind === "reminder" ? "RMD" : "TMR",
                value: fmtClock(best.end - nowSec),
                tool: 1, color: Theme.barBotDim, dim: false
            });
        }

        //pomodoro
        const p = TimeBridge.pomodoro;
        if (p.state === "running" || p.state === "paused") {
            const remain = p.state === "running" ? Math.max(0, (p.end || 0) - nowSec) : (p.left || 0);
            out.push({
                label: p.phase === "focus" ? "FOC" : (p.phase === "short" ? "BRK" : "LNG"),
                value: fmtClock(remain),
                tool: 3, color: p.phase === "focus" ? accent : Theme.barBotDim, dim: p.state === "paused"
            });
        }

        //stopwatch
        if (StopwatchState.running) {
            out.push({
                label: "STW",
                value: fmtClock(Math.floor(StopwatchState.elapsedMs / 1000)),
                tool: 2, color: Theme.barBotDim, dim: false
            });
        }

        //pinned countdown
        const cs = TimeBridge.countdowns;
        for (let i = 0; i < cs.length; i++) {
            if (cs[i].pinned === true) {
                const d = cs[i].date.split("-");
                const tm = cs[i].time.split(":");
                const tgt = new Date(+d[0], +d[1] - 1, +d[2], +tm[0], +tm[1]).getTime();
                if (tgt > now) {
                    out.push({ label: "CNT", value: fmtSpan(tgt - now), tool: 4, color: Theme.barBotDim, dim: false });
                }
                break;
            }
        }
        return out;
    }

    readonly property var cur: items.length > 0 ? items[idx % items.length] : null

    //ticks fast only while something is shown
    Timer {
        interval: root.items.length > 0 ? 1000 : 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.nowMs = Date.now();
            const nowSec = root.nowMs / 1000;
            //something just ran out: pick up the daemon's new state
            const ts = TimeBridge.timers;
            for (let i = 0; i < ts.length; i++) {
                if (ts[i].state === "running" && ts[i].end <= nowSec) {
                    TimeBridge.refreshTimers();
                    break;
                }
            }
            const p = TimeBridge.pomodoro;
            if (p.state === "running" && (p.end || 0) <= nowSec) TimeBridge.refreshPomodoro();
        }
    }

    //rotate when more than one item is active
    Timer {
        interval: 4000
        running: root.items.length > 1
        repeat: true
        onTriggered: root.idx = root.idx + 1
    }

    Column {
        anchors.centerIn: parent
        spacing: 0
        opacity: (root.cur && root.cur.dim) ? 0.45 : 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.cur ? root.cur.label : ""
            color: root.cur ? root.cur.color : Theme.barBotDim
            font.family: "monospace"
            font.pixelSize: 8
            font.weight: Font.Bold
            font.letterSpacing: 1
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.cur ? root.cur.value : ""
            color: Theme.barBotFg
            font.family: "monospace"
            font.pixelSize: 10
            font.weight: Font.Bold
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.cur) ClockBridge.toggleTool(root.cur.tool)
    }
}