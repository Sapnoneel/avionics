import QtQuick

//--- POMODORO VIEW ------------------------------------------------------------
//Focus / break cycles; state lives in time-pomodoro.sh, the daemon advances phases
Item {
    id: root

    property real nowSec: Date.now() / 1000

    readonly property var p: TimeBridge.pomodoro
    readonly property string st: p.state !== undefined ? p.state : "stopped"
    readonly property string phase: p.phase !== undefined ? p.phase : "focus"
    readonly property bool running: st === "running"
    readonly property int sessions: p.sessions !== undefined ? p.sessions : 0
    readonly property int every: p.every !== undefined ? p.every : 4
    readonly property real total: p.total !== undefined ? p.total : 1500
    readonly property real remain: running ? Math.max(0, (p.end || 0) - nowSec) : (p.left !== undefined ? p.left : 1500)
    readonly property real frac: total > 0 ? Math.min(1, remain / total) : 0
    readonly property int filled: phase === "long" ? every : (sessions % every)
    readonly property color accent: Theme.hudHot
    readonly property color phaseColor: phase === "focus" ? accent : Theme.textMain
    readonly property string phaseName: phase === "focus" ? "FOCUS" : (phase === "short" ? "SHORT BREAK" : "LONG BREAK")
    readonly property string stateName: st === "paused" ? "PAUSED" : (st === "stopped" ? "READY" : "")

    //settings as edited in the UI (saved tot he script after a short pause)
    property int cFocus: 25
    property int cShort: 5
    property int cLong: 15
    property int cEvery: 4
    property bool cAuto: true

    function fmtClock(sec) {
        sec = Math.max(0, Math.ceil(sec));
        const m = Math.floor(sec / 60);
        const s = sec % 60;
        const pad = (n) => (n < 10 ? "0" : "") + n;
        return pad(m) + ":" + pad(s);
    }

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

    function primary() {
        if (st === "running") TimeBridge.pomodoroPause();
        else if (st === "paused") TimeBridge.pomodoroResume();
        else TimeBridge.pomodoroStart();
    }

    function bump(key, delta) {
        if (key === "focus") cFocus = clamp(cFocus + delta, 5, 90);
        else if (key === "short") cShort = clamp(cShort + delta, 1, 30);
        else if (key === "long") cLong = clamp(cLong + delta, 5, 60);
        else if (key === "every") cEvery = clamp(cEvery + delta, 2, 8);
        cfgTimer.restart();
    }

    function syncConfig() {
        if (cfgTimer.running) return;                  //don't overwrite what's being edited
        if (p.focus_min === undefined) return;
        cFocus = p.focus_min;
        cShort = p.short_min;
        cLong = p.long_min;
        cEvery = p.every;
        cAuto = p.auto === true;
    }

    onPChanged: syncConfig()

    onVisibleChanged: {
        if (visible) TimeBridge.refreshPomodoro();
    }

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.nowSec = Date.now() / 1000;
            //a phase just ended: pick up the daemon's new state
            if (root.running && (root.p.end || 0) <= root.nowSec) TimeBridge.refreshPomodoro();
        }
    }

    Timer {
        id: cfgTimer
        interval: 600
        onTriggered: TimeBridge.pomodoroConfig(root.cFocus, root.cShort, root.cLong, root.cEvery, root.cAuto)
    }

    Shortcut {
        sequence: "Space"
        enabled: root.visible && ClockBridge.toolsSub === 3
        onActivated: root.primary()
    }

    //--- small building blocks
    component Btn: HudButton {
        height: 36
        letterSpacing: 2
    }

    component Stepper: PanelStepper {}

    //--- phase + big timer
    Text {
        id: phaseText
        anchors.top: parent.top
        anchors.topMargin: 18
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.phaseName + (root.stateName !== "" ? "  -  " + root.stateName : "")
        color: root.phaseColor
        font.family: "monospace"
        font.pixelSize: 12
        font.weight: Font.Bold
        font.letterSpacing: 3
    }

    Text {
        id: big
        anchors.top: phaseText.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.fmtClock(root.remain)
        color: root.running ? Theme.textMain : Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 56
        font.weight: Font.Bold
    }

    //progress bar
    Rectangle {
        id: track
        anchors.top: big.bottom
        anchors.topMargin: 12
        anchors.left: parent.left
        anchors.right: parent.right
        height: 3
        color: Theme.surface

        Rectangle {
            height: parent.height
            width: parent.width * root.frac
            color: root.phaseColor
        }
    }

    //session dots
    Row {
        id: dots
        anchors.top: track.bottom
        anchors.topMargin: 18
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        Repeater {
            model: root.every
            delegate: Rectangle {
                required property int index
                width: 10
                height: 10
                color: index < root.filled ? root.accent : "transparent"
                border.color: index < root.filled ? root.accent : Theme.border
                border.width: 1
            }
        }
    }

    Text {
        id: doneText
        anchors.top: dots.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: "SESSIONS DONE  " + root.sessions
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    //--- buttons
    Row {
        id: buttons
        anchors.top: doneText.bottom
        anchors.topMargin: 22
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        Btn {
            width: (root.width - 20) / 3
            primary: !root.running
            label: root.st === "running" ? "PAUSE" : (root.st === "paused" ? "RESUME": "START")
            onClicked: root.primary()
        }
        Btn {
            width: (root.width - 20) / 3
            label: "SKIP"
            onClicked: TimeBridge.pomodoroSkip()
        }
        Btn {
            width: (root.width - 20) / 3
            label: "RESET"
            dim: root.st === "stopped" && root.sessions === 0 && root.phase === "focus"
            onClicked: TimeBridge.pomodoroReset()
        }
    }

    Text {
        anchors.top: buttons.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: "SPACE START/PAUSE"
        color: Theme.dim
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }

    //--- settings
    Text {
        id: setHeader
        anchors.top: buttons.bottom
        anchors.topMargin: 34
        text: "SETTINGS  (APPLY FROM THE NEXT PHASE)"
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    Row {
        id: setRow1
        anchors.top: setHeader.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        Stepper {
            width: (root.width - 20) / 3
            label: "FOCUS MIN"
            valueText: root.cFocus
            onMinus: root.bump("focus", -5)
            onPlus: root.bump("focus", 5)
        }
        Stepper {
            width: (root.width - 20) / 3
            label: "SHORT BREAK"
            valueText: root.cShort
            onMinus: root.bump("short", -1)
            onPlus: root.bump("short", 1)
        }
        Stepper {
            width: (root.width - 20) / 3
            label: "LONG BREAK"
            valueText:root.cLong
            onMinus: root.bump("long", -5)
            onPlus: root.bump("long", 5)
        }
    }

    Row {
        anchors.top: setRow1.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        Stepper {
            width: (root.width - 20) / 3
            label: "SESSIONS / SET"
            valueText: root.cEvery
            onMinus: root.bump("every", -1)
            onPlus: root.bump("every", 1)
        }
        Item {
            width: (root.width - 20) / 3 * 2 + 10
            height: 50

            Text {
                text: "AUTO-START NEXT PHASE"
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }
            Rectangle {
                y: 16
                width: parent.width
                height: 32
                color: root.cAuto ? Theme.textMain : (autoMouse.containsMouse ? Theme.surface : "transparent")
                border.color: root.cAuto ? Theme.textMain : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: root.cAuto ? "ON" : "OFF"
                    color: root.cAuto ? Theme.barBg : Theme.textMain
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.letterSpacing: 2
                }
                MouseArea {
                    id: autoMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.cAuto = !root.cAuto;
                        cfgTimer.restart();
                    }
                }
            }
        }
    }
}