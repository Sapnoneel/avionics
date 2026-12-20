import QtQuick

//--- COUNTDOWNS VIEW ------------------------------------------------------------------
//Countdowns to a date (+ optional time), one can be pinned for the bar
Item {
    id: root

    signal requestBodyFocus()

    property real nowMs: Date.now()
    property bool formOpen: false
    property string editId: ""
    property string error: ""
    property bool deleteArmed: false

    readonly property var dayShort: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var monthShort: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

    //--- helpers
    function pad(n) { return (n < 10 ? "0" : "") + n; }

    //"2026-12-25", "25/12/2026", "25-12-2026", "+30" -> "YYYY-MM-DD", "" if invalid
    function normDate(str) {
        const s = str.trim();
        let y, m, d;
        let r = s.match(/^(\d{4})-(\d{1,2})-(\d{1,2})$/);
        if (r) {
            y = +r[1]; m = +r[2]; d = +r[3];
        } else {
            r = s.match(/^(\d{1,2})[\/.-](\d{1,2})[\/.-](\d{4})$/);
            if (r) {
                d = +r[1]; m = +r[2]; y = +r[3];
            } else {
                r = s.match(/^\+(\d{1,4})$/);
                if (!r) return "";
                const t = new Date();
                t.setDate(t.getDate() + parseInt(r[1], 10));
                y = t.getFullYear(); m = t.getMonth() + 1; d = t.getDate();
            }
        }
        const chk = new Date(y, m - 1, d);
        if (chk.getFullYear() !== y || chk.getMonth() !== m - 1 || chk.getDate() !== d) return "";
        return y + "-" + pad(m) + "-" + pad(d);
    }

    //"9pm", "21:00", "0930", "" -> "HH:MM" ("" means 00:00), "x" if invalid
    function normTime(str) {
        const s = str.trim().toLowerCase().replace(/\s+/g, "");
        if (s === "") return "00:00";
        const m = s.match(/^(\d{1,2})(?::?(\d{2}))?(am|pm)?$/);
        if (!m) return "";
        let h = parseInt(m[1], 10);
        const min = m[2] !== undefined ? parseInt(m[2], 10) : 0;
        const ap = m[3];
        if (min > 59) return "";
        if (ap) {
            if (h < 1 || h > 12) return "";
            if (ap === "pm" && h < 12) h += 12;
            if (ap === "am" && h === 12) h = 0;
        } else if (h > 23) {
            return "";
        }
        return pad(h) + ":" + pad(min);
    }

    function target(c) {
        const d = c.date.split("-");
        const t = c.time.split(":");
        return new Date(+d[0], +d[1] - 1, +d[2], +t[0], +t[1]);
    }

    function fmtSpan(ms) {
        const mins = Math.floor(Math.abs(ms) / 60000);
        const d = Math.floor(mins / 1440);
        const h = Math.floor((mins % 1440) / 60);
        const m = mins % 60;
        if (d > 0) return d + "D " + h + "H";
        if (h > 0) return h + "H " + m + "M";
        return m + "M";
    }

    function dateLine(c) {
        const t = target(c);
        return dayShort[t.getDay()] + " " + t.getDate() + " " + monthShort[t.getMonth()] + " " + t.getFullYear() + " " + c.time;
    }

    //upcoming first (soonest on top), then passed (most recent first)
    readonly property var sorted: {
        const now = nowMs;
        const up = [];
        const past = [];
        const src = TimeBridge.countdowns;
        for (let i = 0; i < src.length; i++) {
            if (target(src[i]).getTime() > now) up.push(src[i]);
            else past.push(src[i]);
        }
        up.sort((a, b) => target(a).getTime() - target(b).getTime());
        past.sort((a, b) => target(b).getTime() - target(a).getTime());
        return up.concat(past);
    }

    //--- form actions
    function begin() {
        error = "";
        deleteArmed = false;
        formOpen = true;
        labelField.textInput.forceActiveFocus();
    }

    function openNew() {
        editId = "";
        labelField.text = "";
        dateField.text = "";
        timeField.text = "";
        begin();
    }

    function openEdit(c) {
        editId = c.id;
        labelField.text = c.label;
        dateField.text = c.date;
        timeField.text = c.time === "00:00" ? "" :c.time;
        begin();
    }

    function closeForm() {
        formOpen = false;
        root.requestBodyFocus();
    }

    function save() {
        const label = labelField.text.trim();
        if (label === "") {
            error = "give it a label";
            return;
        }
        const d = normDate(dateField.text);
        if (d === "") {
            error = "bad date - try 2026-12-25, 25/12/2026 or +30";
            return;
        }
        const t = normTime(timeField.text);
        if ( t === "") {
            error = "bad time - try 09:00 or 9pm (blank = 00:00)";
            return;
        }
        error = "";
        if (editId === "") TimeBridge.countdownAdd(label, d, t);
        else TimeBridge.countdownUpdate(editId, label, d, t);
        closeForm();
    }

    function askDelete() {
        if (!deleteArmed) {
            deleteArmed = true;
            armTimer.restart();
        } else {
            armTimer.stop();
            deleteArmed = false;
            TimeBridge.countdownDelete(editId);
            closeForm();
        }
    }

    onVisibleChanged: {
        if (visible) {
            formOpen = false;
            TimeBridge.refreshCountdowns();
        }
    }

    Timer {
        interval: 30000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.nowMs = Date.now()
    }

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.deleteArmed = false
    }

    //--- small building blocks
    component Chip: HudButton {
        height: 28
        fontSize: 10
    }

    component Btn: HudButton {}

    //--- header
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 30

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "COUNTDOWNS  " + TimeBridge.countdowns.length
            color: Theme.textMuted
            font.family: "monospace"
            font.pixelSize: 10
            font.letterSpacing: 1
        }
        Chip {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 72
            label: "+ ADD"
            active: true
            onClicked: root.openNew()
        }
    }

    //--- list
    ListView {
        id: list
        anchors.top: header.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.sorted

        delegate: Item {
            id: row
            required property var modelData
            readonly property real remainMs: root.target(modelData).getTime() - root.nowMs
            readonly property bool passed: remainMs <= 0
            width: list.width
            height: 66

            Rectangle {
                anchors.fill: parent
                color: rowMouse.containsMouse ? Theme.field : "transparent"
            }
            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openEdit(row.modelData)
            }

            Text {
                anchors.left: parent.left
                anchors.right: spanText.left
                anchors.rightMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 8
                text: row.modelData.label
                color: row.passed ? Theme.textMuted : Theme.textMain
                font.family: "monospace"
                font.pixelSize: 14
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
            Text {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 9
                text: root.dateLine(row.modelData)
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }
            Text {
                id: spanText
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 6
                text: row.passed ? "PASSED" : root.fmtSpan(row.remainMs)
                color: row.passed ? Theme.faint : Theme.textMain
                font.family: "monospace"
                font.pixelSize: row.passed ? 14 : 20
                font.weight: Font.Bold
            }
            Text {
                anchors.right: parent.right
                anchors.top: spanText.bottom
                anchors.topMargin: 2
                visible: row.passed
                text: root.fmtSpan(row.remainMs) + " AGO"
                color: Theme.faint
                font.family: "monospace"
                font.pixelSize: 10
            }

            //pin chip
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: 62
                height: 18
                color: row.modelData.pinned ? Theme.textMain : (pinMouse.containsMouse ? Theme.surface : "transparent")
                border.color: row.modelData.pinned ? Theme.textMain : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: row.modelData.pinned ? "PINNED" : "PIN"
                    color: row.modelData.pinned ? Theme.barBg : Theme.textMuted
                    font.family: "monospace"
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TimeBridge.countdownPin(row.modelData.id, !row.modelData.pinned)
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.surface
            }
        }
    }

    Text {
        anchors.top: header.bottom
        anchors.topMargin: 30
        anchors.horizontalCenter: parent.horizontalCenter
        visible: list.count === 0
        text: "NO COUNTDOWNS - PRESS + ADD"
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: 2
    }

    //--- add / edit form (covers the list)
    Item {
        id: form
        anchors.fill: parent
        visible: root.formOpen
        z: 10

        Rectangle {
            anchors.fill: parent
            color: Theme.barBg
        }
        MouseArea { anchors.fill: parent }

        Column {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12

            Text {
                text: root.editId === "" ? "NEW COUNTDOWN" : "EDIT COUNTDOWN"
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
                font.weight: Font.Bold
                font.letterSpacing: 2
            }

            ToolField {
                id: labelField
                width: parent.width
                label: "LABEL"
                hint: "Final exam"
                escapeAccepts: true
                nextItem: dateField.textInput
                prevItem: timeField.textInput
                onAccepted: root.save()
                onEscaped: root.closeForm()
            }

            ToolField {
                id: dateField
                width: parent.width
                label: "DATE  (2026-12-25  25/12/2026  +30)"
                hint: "2026-12-25"
                escapeAccepts: true
                nextItem: timeField.textInput
                prevItem: labelField.textInput
                onAccepted: root.save()
                onEscaped: root.closeForm()
            }

            ToolField {
                id: timeField
                width: parent.width
                label: "TIME  (OPTIONAL: 09:00  9pm)"
                hint: "00:00"
                escapeAccepts: true
                nextItem: labelField.textInput
                prevItem: dateField.textInput
                onAccepted: root.save()
                onEscaped: root.closeForm()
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

            Row {
                spacing: 10
                Btn {
                    label: "SAVE"
                    primary: true
                    onClicked: root.save()
                }
                Btn {
                    label: "CANCEL"
                    onClicked: root.closeForm()
                }
                Btn {
                    visible: root.editId !== ""
                    label: root.deleteArmed ? "SURE?" : "DELETE"
                    danger: true
                    onClicked: root.askDelete()
                }
            }
        }
    }
}