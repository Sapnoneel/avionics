pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- TIME BRIDGE -------------------------------------------------------
//Loads events from time-events.sh and answers "what happens on day X"
Singleton {
    id: root

    property var events: []
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/time-events.sh"

    function refresh() {
        listProc.running = false;
        listProc.running = true;
    }

    property bool busy: false
    signal opDone(bool ok, string message)

    //runs time-events.sh <args...>; stdout = "<exit code>\n<message>" so there is no stdout/stderr race
    function run(args) {
        if (busy) return;
        busy = true;
        opProc.command = ["bash", "-c", 'out=$("$@" 2>&1); rc=$?; printf "%s\\n%s" "$rc" "$out"', "_", root.script].concat(args);
        opProc.running = false;
        opProc.running = true;
        watchdog.restart();
    }

    function addEvent(d, t, title, note, remind, repeat) {
        run(["add", d, t, title, note, String(remind), repeat]);
    }
    function updateEvent(id, d, t, title, note, remind, repeat) {
        run(["update", id, d, t, title, note, String(remind), repeat]);
    }
    function deleteEvent(id) {
        run(["delete", id]);
    }

    function finish(txt) {
        watchdog.stop();
        busy = false;
        const nl = txt.indexOf("\n");
        const rc = parseInt(nl >= 0 ? txt.substring(0, nl) : txt, 10);
        const msg = nl >= 0 ? txt.substring(nl + 1).trim() : "";
        if (rc === 0) {
            refresh();
            opDone(true, "");
        } else {
            opDone(false, msg.length > 0 ? msg : "failed");
        }
    }

    //--- timers (time-timers.sh) ----------------------------------------------------
    property var timers: []
    property bool timersDirty: false
    readonly property string timersScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/time-timers.sh"

    function refreshTimers() {
        if (timersListProc.running) {
            timersDirty = true;
            return;
        }
        timersListProc.running = true;
    }

    function parseTimers(txt) {
        try {
            const v = JSON.parse(txt);
            if (Array.isArray(v)) root.timers = v;
        } catch (e) {
            console.warn("TimeBridge: bad timers JSON");
        }
        if (timersDirty) {
            timersDirty = false;
            timersRefresh.restart();
        }
    }

    //fire-and-force (a shared Process would kill an in-flight run), then re-read the list
    function timerCmd(args) {
        Quickshell.execDetached([root.timersScript]. concat(args));
        timersRefresh.restart();
    }
    function timerAdd(secs, label, kind) { timerCmd(["add", String(secs), label, kind]); }
    function timerPause(id) { timerCmd(["pause", id]); }
    function timerResume(id) { timerCmd(["resume", id]); }
    function timerReset(id) { timerCmd(["reset", id]); }
    function timerDelete(id) { timerCmd(["delete", id]); }

    function parse(txt) {
        try {
            const v = JSON.parse(txt);
            if (Array.isArray(v)) root.events = v;
        } catch (e) {
            console.warn("TimeBridge: bad event JSON");
        }
    }

    function pad(n) { return (n < 10 ? "0" : "") + n; }

    function dateKey(d) {
        return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
    }

    //does event e (with its repeat rule) happen on day d?
    function occursOn(e, d) {
        const p = e.date.split("-");
        const sy = parseInt(p[0], 10), sm = parseInt(p[1], 10) - 1, sd = parseInt(p[2], 10);
        const start = new Date(sy, sm, sd);
        const day = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        if (day < start) return false;
        switch (e.repeat) {
            case "daily": return true;
            case "weekly": return day.getDay() === start.getDay();
            case "monthly": return day.getDate() === sd;
            case "yearly": return day.getMonth() === sm && day.getDate() === sd;
            default: return day.getTime() === start.getTime();
        }
    }

    //events on day d, all-day first then by time
    function eventsFor(d) {
        const out = [];
        for (let i = 0; i < events.length; i++) {
            if (occursOn(events[i], d)) out.push(events[i]);
        }
        out.sort((a, b) => (a.time < b.time) ? -1 : (a.time > b.time ? 1 : 0));
        return out;
    }

    Process {
        id: listProc
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    Process {
        id: opProc
        stdout: StdioCollector {
            onStreamFinished: root.finish(this.text)
        }
    }

    Process {
        id: timersListProc
        command: [root.timersScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parseTimers(this.text)
        }
    }

    Process {
        id: alarmsListProc
        command: [root.alarmsScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parseAlarms(this.text)
        }
    }

    Process {
        id: countdownsListProc
        command: [root.countdownsScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parseCountdowns(this.text)
        }
    }

    Process {
        id: pomodoroGetProc
        command: [root.pomodoroScript, "get"]
        stdout: StdioCollector {
            onStreamFinished: root.parsePomodoro(this.text)
        }
    }

    Process {
        id: settingsGetProc
        command: [root.settingsScript, "get"]
        stdout: StdioCollector {
            onStreamFinished: root.parseSettings(this.text)
        }
    }

    Timer {
        id: timersRefresh
        interval: 400
        onTriggered: root.refreshTimers()
    }

    Timer {
        id: alarmsRefresh
        interval: 400
        onTriggered: root.refreshAlarms()
    }

    Timer {
        id: countdownsRefresh
        interval: 400
        onTriggered: root.refreshCountdowns()
    }

    Timer {
        id: pomodoroRefresh
        interval: 400
        onTriggered: root.refreshPomodoro()
    }

    Timer {
        id: settingsRefresh
        interval: 400
        onTriggered: root.refreshSettings()
    }

    //a failed spawn is silent, so doesn't stay "busy" forever
    Timer {
        id: watchdog
        interval: 5000
        onTriggered: {
            root.busy = false;
            root.opDone(false, "timed out");
        }
    }

    //keeps timers / pomodoro fresh for the bar indicator, also when they were changed from a terminal
    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: {
            root.refreshTimers();
            root.refreshPomodoro();
        }
    }

    //--- alarms (time-alarms.sh) ------------------------------------------------
    property var alarms: []
    property bool alarmsDirty: false
    readonly property string alarmsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/time-alarms.sh"

    function refreshAlarms() {
        if (alarmsListProc.running) {
            alarmsDirty = true;
            return;
        }
        alarmsListProc.running = true;
    }

    function parseAlarms(txt) {
        try {
            const v = JSON.parse(txt);
            if (Array.isArray(v)) root.alarms = v;
        } catch (e) {
            console.warn("TimeBridge: bad alarms JSON");
        }
        if (alarmsDirty) {
            alarmsDirty = false;
            alarmsRefresh.restart();
        }
    }

    function alarmCmd(args) {
        Quickshell.execDetached([root.alarmsScript].concat(args));
        alarmsRefresh.restart();
    }
    function alarmAdd(time, label, days) { alarmCmd(["add", time, label, days]); }
    function alarmUpdate(id, time, label, days) { alarmCmd(["update", id, time, label, days]); }
    function alarmSet(id, on) { alarmCmd(["set", id, on ? "on" : "off"]); }
    function alarmDelete(id) { alarmCmd(["delete", id]); }

    //--- countdowns (time-countdowns.sh) -------------------------------------------------------------
    property var countdowns: []
    property bool countdownsDirty: false
    readonly property string countdownsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/time-countdowns.sh"

    function refreshCountdowns() {
        if (countdownsListProc.running) {
            countdownsDirty = true;
            return;
        }
        countdownsListProc.running = true;
    }

    function parseCountdowns(txt) {
        try {
            const v = JSON.parse(txt);
            if (Array.isArray(v)) root.countdowns = v;
        } catch (e) {
            console.warn("TimeBridge: bad countdowns JSON");
        }
        if (countdownsDirty) {
            countdownsDirty = false;
            countdownsRefresh.restart();
        }
    }

    function countdownCmd(args) {
        Quickshell.execDetached([root.countdownsScript].concat(args));
        countdownsRefresh.restart();
    }
    function countdownAdd(label, date, time) { countdownCmd(["add", label, date, time]); }
    function countdownUpdate(id, label, date, time) { countdownCmd(["update", id, label, date, time]); }
    function countdownPin(id, on) { countdownCmd(["pin", id, on ? "on" : "off"]); }
    function countdownDelete(id) { countdownCmd(["delete", id]); }

    //--- pomodoro (time-pomodoro.sh) ---------------------------------------------------------
    property var pomodoro: ({})
    property bool pomodoroDirty: false
    readonly property string pomodoroScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/time-pomodoro.sh"

    function refreshPomodoro() {
        if (pomodoroGetProc.running) {
            pomodoroDirty = true;
            return;
        }
        pomodoroGetProc.running = true;
    }

    function parsePomodoro(txt) {
        try {
            const v = JSON.parse(txt);
            if (v && typeof v === "object" && !Array.isArray(v)) root.pomodoro = v;
        } catch (e) {
            console.warn("TimeBridge: bad pomodoro JSON");
        }
        if (pomodoroDirty) {
            pomodoroDirty = false;
            pomodoroRefresh.restart();
        }
    }

    function pomodoroCmd(args) {
        Quickshell.execDetached([root.pomodoroScript].concat(args));
        pomodoroRefresh.restart();
    }
    function pomodoroStart() { pomodoroCmd(["start"]); }
    function pomodoroPause() { pomodoroCmd(["pause"]); }
    function pomodoroResume() { pomodoroCmd(["resume"]); }
    function pomodoroSkip() { pomodoroCmd(["skip"]); }
    function pomodoroReset() { pomodoroCmd(["reset"]); }
    function pomodoroConfig(focus, shortMin, longMin, every, auto) {
        pomodoroCmd(["config", String(focus), String(shortMin), String(longMin), String(every), auto ? "on" : "off"]);
    }

    //--- settings (time-settings.sh) --------------------------------------------------------------
    property var settings: ({})
    property bool settingsDirty: false
    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/quickshell/scripts"
    readonly property string settingsScript: scriptsDir + "/time-settings.sh"

    function refreshSettings() {
        if (settingsGetProc.running) {
            settingsDirty = true;
            return;
        }
        settingsGetProc.running = true;
    }

    function parseSettings(txt) {
        try {
            const v = JSON.parse(txt);
            if (v && typeof v == "object" && !Array.isArray(v)) root.settings = v;
        } catch (e) {
            console.warn("TimeBridge: bad settings JSON");
        }
        if (settingsDirty) {
            settingsDirty = false;
            settingsRefresh.restart();
        }
    }

    function settingSet(key, value) {
        Quickshell.execDetached([root.settingsScript, "set", key, String(value)]);
        settingsRefresh.restart();
    }

    //kind: "alarm" or "notice" (runs the real alert path with the saved settings)
    function runAlertTest(kind) {
        Quickshell.execDetached(["python3", root.scriptsDir + "/time_alert.py", kind, "Test " + kind, "Settings test"]);
    }
}