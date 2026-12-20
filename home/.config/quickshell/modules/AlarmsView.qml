import QtQuick

//--- ALARMS VIEW --------------------------------------------------
//List with ON/OFF switches + add/edit form (talks to TimeBridge only)
Item {
    id: root

    signal requestBodyFocus()

    property real nowMs: Date.now()
    property bool formOpen: false
    property string editId: ""
    property string error: ""
    property bool deleteArmed: false
    property var daysSel: [false, false, false, false, false, false, false]

    readonly property var dayLetters: ["S", "M", "T", "W", "T", "F", "S"]
    readonly property var dayShort: ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
    readonly property var monthShort: ["JN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var presets: [
        { label: "ONCE", days: [false, false, false, false, false, false, false] },
        { label: "WEEKDAYS", days: [false, true, true, true, true, true, false] },
        { label: "DAILY", days: [true, true, true, true, true, true, true] }
    ]

    //--- helpers
    function pad(n) { return (n < 10 ? "0" : "") + n; }

    //"7:30pm", "730", "07:30", "7pm" -> "HH:MM" (24h), "" if invalid
    function normTime(str) {
        const s = str.trim().toLowerCase().replace(/\s+/g, "");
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

    function parts12(t) {
        const h = parseInt(t.substring(0, 2), 10);
        const h12 = (h % 12) === 0 ? 12 : h % 12;
        return { t: pad(h12) + ":" + t.substring(3, 5), ap: h >= 12 ? "PM" : "AM" };
    }

    function shortDate(d) {
        const p = d.split("-");
        if (p.length !== 3) return "";
        return parseInt(p[2], 10) + " " + monthShort[parseInt(p[1], 10) - 1];
    }

    //next time this alarm will ring (Date) or null
    function nextRing(a, nowMs) {
        const p = a.time.split(":");
        const hh = parseInt(p[0], 10), mm = parseInt(p[1], 10);
        const now = new Date(nowMs);
        if (!a.days || a.days.length === 0) {
            const d = a.date.split("-");
            if (d.length !== 3) return null;
            const t = new Date(+d[0], +d[1] - 1, +d[2], hh, mm);
            return t > now ? t : null;
        }
        for (let i = 0; i < 8; i++) {
            const t = new Date(now.getFullYear(), now.getMonth(), now.getDate() + i, hh, mm);
            if (t > now && a.days.indexOf(t.getDay()) >= 0) return t;
        }
        return null;
    }

    function fmtIn(ms) {
        const mins = Math.max(0, Math.round(ms / 60000));
        const d = Math.floor(mins / 1440);
        const h = Math.floor((mins % 1440) / 60);
        const m = mins % 60;
        if (d > 0) return d + "D " + h + "H";
        if (h > 0) return h + "H " + m + "M";
        return m + "M";
    }

    function daysCsv() {
        const out = [];
        for (let i = 0; i < 7; i++) if (daysSel[i]) out.push(i);
        return out.join(",");
    }

    function matches(arr) {
        for (let i = 0; i < 7; i++) if (daysSel[i] !== arr[i]) return false;
        return true;
    }

    function toggleDay(i) {
        const a = daysSel.slice();
        a[i] = !a[i];
        daysSel = a;
    }

    //--- form actions
    function begin() {
        error = ""
        deleteArmed = false;
        formOpen = true;
        timeField.textInput.forceActiveFocus();
    }

    function openNew() {
        editId = "";
        timeField.text = "";
        labelField.text = "";
        daysSel = [false, false, false, false, false, false, false];
        begin();
    }

    function openEdit(a) {
        editId = a.id;
        timeField.text = a.time;
        labelField.text = a.label;
        const sel = [];
        for (let i = 0; i < 7; i++) sel.push((a.days || []).indexOf(i) >= 0);
        daysSel = sel;
        begin();
    }

    function closeForm() {
        formOpen = false;
        root.requestBodyFocus();
    }

    function save() {
        const t = normTime(timeField.text);
        if (t === "") {
            error = "bad time - try 07:00, 730 or 7:30pm";
            return;
        }
        error = "";
        const label = labelField.text.trim();
        if (editId === "") TimeBridge.alarmAdd(t, label, daysCsv());
        else TimeBridge.alarmUpdate(editId, t, label, daysCsv());
        closeForm();
    }

    function askDelete() {
        if (!deleteArmed) {
            deleteArmed = true;
            armTimer.restart();
        } else {
            armTimer.stop();
            deleteArmed = false;
            TimeBridge.alarmDelete(editId);
            closeForm();
        }
    }

    onVisibleChanged: {
        if (visible) {
            formOpen = false;
            TimeBridge.refreshAlarms();
        }
    }

    //keeps the "IN 5H 12M" texts fresh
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
            text: "ALARMS  " + TimeBridge.alarms.length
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
        model: TimeBridge.alarms

        delegate: Item {
            id: row
            required property var modelData
            readonly property bool on: modelData.enabled === true
            readonly property var p12: root.parts12(modelData.time)
            readonly property var nxt: on ? root.nextRing(modelData, root.nowMs) : null
            readonly property bool once: !modelData.days || modelData.days.length === 0
            width: list.width
            height: 72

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
                id: timeText
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.topMargin: 6
                text: row.p12.t
                color: row.on ? Theme.textMain : Theme.faint
                font.family: "monospace"
                font.pixelSize: 24
                font.weight: Font.Bold
            }
            Text {
                anchors.left: timeText.right
                anchors.leftMargin: 6
                anchors.baseline: timeText.baseline
                text: row.p12.ap
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
            }
            Text {
                anchors.left: parent.left
                anchors.right: ringText.left
                anchors.rightMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 40
                text: row.modelData.label
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            //weekday letters, or ONCE + date
            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                visible: !row.once
                Repeater {
                    model: 7
                    delegate: Text {
                        required property int index
                        width: 16
                        text: root.dayLetters[index]
                        color: row.modelData.days.indexOf(index) >= 0 ? (row.on ? Theme.textMain : Theme.textMuted) : Theme.border
                        font.family: "monospace"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }
            }
            Text {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                visible: row.once
                text: "ONCE  " + root.shortDate(row.modelData.date)
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }

            //ON/OFF switch
            Rectangle {
                id: sw
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 10
                width: 46
                height: 22
                color: row.on ? Theme.textMain : "transparent"
                border.color: row.on ? Theme.textMain : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: row.on ? "ON" : "OFF"
                    color: row.on ? Theme.barBg : Theme.textMuted
                    font.family: "monospace"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TimeBridge.alarmSet(row.modelData.id, !row.on)
                }
            }
            Text {
                id: ringText
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 40
                text: row.nxt ? "IN " + root.fmtIn(row.nxt.getTime() - root.nowMs) : ""
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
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
        text: "NO ALARMS - PRESS + ADD"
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
                text: root.editId === "" ? "NEW ALARM" : "EDIT ALARM"
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
                font.weight: Font.Bold
                font.letterSpacing: 2
            }

            ToolField {
                id: timeField
                width: parent.width
                label: "TIME  (07:00  730  7:30pm)"
                hint: "07:00"
                escapeAccepts: true
                nextItem: labelField.textInput
                prevItem: labelField.textInput
                onAccepted: root.save()
                onEscaped: root.closeForm()
            }

            ToolField {
                id: labelField
                width: parent.width
                label: "LABEL (OPTIONAL)"
                hint: "Alarm"
                escapeAccepts: true
                nextItem: timeField.textInput
                prevItem: timeField.textInput
                onAccepted: root.save()
                onEscaped: root.closeForm()
            }

            Text {
                text: "REPEAT ON  (NONE = RING ONCE)"
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }

            Row {
                spacing: 6
                Repeater {
                    model: 7
                    delegate: Chip {
                        required property int index
                        width: (root.width - 36) / 7
                        label: root.dayShort[index]
                        active: root.daysSel[index]
                        onClicked: root.toggleDay(index)
                    }
                }
            }

            Row {
                spacing: 6
                Repeater {
                    model: root.presets
                    delegate: Chip {
                        required property var modelData
                        width: (root.width - 12) / 3
                        label: modelData.label
                        active: root.matches(modelData.days)
                        onClicked: root.daysSel = modelData.days.slice()
                    }
                }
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