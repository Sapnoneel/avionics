import QtQuick

//--- TIMER VIEW ---------------------------------------------------------------
//Presets, custom entry, quick reminder, and the live list of timers
Item {
    id: root

    signal requestBodyFocus()

    property real nowSec: Date.now() / 1000
    property string error: ""

    //--- helpers
    function parseDuration(str) {
        const s = str.trim().toLowerCase();
        if (s === "") return 0;
        if (/^\d+$/.test(s)) return parseInt(s, 10) * 60;             //bare number = minutes
        let m = s.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?$/);          //5:00 or 1:30:00
        if (m) {
            if (m[3] !== undefined) return (+m[1]) * 3600 + (+m[2]) * 60 + (+m[3]);
            return (+m[1]) * 60 + (+m[2]);
        }
        m = s.match(/^(?:(\d+)\s*h)?\s*(?:(\d+)\s*m)?\s*(?:(\d+)\s*s)?$/);     //1h30, 90s, 12m
        if (m && (m[1] || m[2] || m[3])) return (+(m[1] || 0)) * 3600 + (+(m[2] || 0)) * 60 + (+(m[3] || 0));
        return 0;
    }

    function fmtClock(sec) {
        sec = Math.max(0, Math.ceil(sec));
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        const p = (n) => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + p(m) + ":" + p(s) : p(m) + ":" + p(s);
    }

    function fmtDur(sec) {
        sec = Math.round(sec);
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        const out = [];
        if (h) out.push(h + "H");
        if (m) out.push(m + "M");
        if (s && !h) out.push(s + "S");
        return out.length ? out.join(" ") : "0S";
    }

    function startPreset(secs) {
        error = "";
        TimeBridge.timerAdd(secs, labelField.text.trim(), "timer");
        labelField.text = "";
    }

    function startCustom() {
        const secs = parseDuration(customField.text);
        if (secs < 1 || secs > 604800) {
            error = "bad duration - try 90s, 12m, 1h30m or 5:00";
            return;
        }
        error = "";
        TimeBridge.timerAdd(secs, labelField.text.trim(), "timer");
        customField.text = "";
        labelField.text = "";
        root.requestBodyFocus();
    }

    function startQuick() {
        const s = quickField.text.trim();
        const sp = s.search(/\s/);
        const tok = sp < 0 ? s : s.substring(0, sp);
        const rest = sp < 0 ? "" : s.substring(sp + 1).trim();
        const secs = parseDuration(tok);
        if (secs < 1 || secs > 604800) {
            error = "start with a duration - ex: 30m call mom";
            return;
        }
        error = "";
        TimeBridge.timerAdd(secs, rest, "reminder");
        quickField.text = "";
        root.requestBodyFocus();
    }

    onVisibleChanged: if (visible) TimeBridge.refreshTimers()

    //ticks the countdowns; refreshes the list when something has just run out
    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.nowSec = Date.now() / 1000;
            for (let i = 0; i < TimeBridge.timers.length; i++) {
                const t = TimeBridge.timers[i];
                if (t.state === "running" && t.end <= root.nowSec) {
                    TimeBridge.refreshTimers();
                    break;
                }
            }
        }
    }

    component SmallBtn: HudButton {
        width: 28
        height: 22
        fontSize: 11
        letterSpacing: 0
    }

    //--- inputs
    Column {
        id: form
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        ToolField {
            id: labelField
            width: parent.width
            label: "LABEL (OPTIONAL)"
            nextItem: customField.textInput
            prevItem: quickField.textInput
        }

        Row {
            spacing: 6
            Repeater {
                model: [
                    { s: 60, l: "1M" }, { s: 300, l: "5M" }, { s: 600, l: "10M" },
                    { s: 900, l: "15M" }, { s: 1500, l: "25M" }, { s: 2700, l: "45M" }, { s: 3600, l: "1H" }
                ]
                delegate: HudButton {
                    required property var modelData
                    width: (root.width - 36) / 7
                    height: 28
                    fontSize: 11
                    letterSpacing: 0
                    label: modelData.l
                    onClicked: root.startPreset(modelData.s)
                }
            }
        }

        ToolField {
            id: customField
            width: parent.width
            label: "CUSTOM (90s  12m  1h30m  5:00)"
            buttonText: "START"
            nextItem: quickField.textInput
            prevItem: labelField.textInput
            onAccepted: root.startCustom()
            onButtonClicked: root.startCustom()
        }

        ToolField {
            id: quickField
            width: parent.width
            label: "QUICK REMINDER  (30m call mom)"
            buttonText: "SET"
            nextItem: labelField.textInput
            prevItem: customField.textInput
            onAccepted: root.startQuick()
            onButtonClicked: root.startQuick()
        }

        Text {
            width: parent.width
            visible: root.error !== ""
            text: root.error
            color: Theme.hudHot
            wrapMode: Text.Wrap
            font.family: "monospace"
            font.pixelSize: 11
        }
    }

    //--- list
    Text {
        id: listHeader
        anchors.top: form.bottom
        anchors.topMargin: 12
        text: "ACTIVE  " + TimeBridge.timers.length
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    ListView {
        id: list
        anchors.top: listHeader.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: TimeBridge.timers

        delegate: Item {
            id: row
            required property var modelData
            readonly property bool running: modelData.state === "running"
            readonly property real remain: running ? Math.max(0, modelData.end - root.nowSec) : modelData.left
            readonly property real frac: modelData.duration > 0 ? Math.min(1, remain / modelData.duration) : 0
            width: list.width
            height: 60

            Text {
                anchors.left: parent.left
                anchors.right: clockText.left
                anchors.rightMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 6
                text: row.modelData.label
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            Text {
                id: clockText
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 2
                text: root.fmtClock(row.remain)
                color: row.running ? Theme.textMain : Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 20
                font.weight: Font.Bold
            }
            Text {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: (row.modelData.kind === "reminder" ? "REMINDER " : "TIMER ") + root.fmtDur(row.modelData.duration) + (row.running ? "" : "  PAUSED")
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 9
                font.letterSpacing: 1
            }
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                spacing: 4
                SmallBtn {
                    label: row.running ? "||" : ">"
                    onClicked: row.running ? TimeBridge.timerPause(row.modelData.id) : TimeBridge.timerResume(row.modelData.id)
                }
                SmallBtn {
                    label: "R"
                    onClicked: TimeBridge.timerReset(row.modelData.id)
                }
                SmallBtn {
                    label: "X"
                    onClicked: TimeBridge.timerDelete(row.modelData.id)
                }
            }
            //progress bar
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 2
                color: Theme.surface
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width * row.frac
                height: 2
                color: row.running ? Theme.hudHot : Theme.dim
            }
        }
    }

    Text {
        anchors.top: listHeader.bottom
        anchors.topMargin: 24
        anchors.horizontalCenter: parent.horizontalCenter
        visible: list.count === 0
        text: "NO ACTIVE TIMERS"
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: 2
    }
}