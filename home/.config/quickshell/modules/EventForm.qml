import QtQuick

//--- EVENT FORM -----------------------------------------------------
//Add/edit form, shown over the calendar; talks to TimeBridge only
Item {
    id: form

    property string eventId: ""
    property string errorText: ""
    property bool deleteArmed: false
    property int remindIdx: 0
    property int repeatIdx: 0

    readonly property var remindValues: [-1, 0, 5, 10, 30, 60, 1440]
    readonly property var remindLabels: ["NONE", "AT TIME", "5 MIN", "10 MIN", "30 MIN", "1 HOUR", "1 DAY"]
    readonly property var repeatValues: ["none", "daily", "weekly", "monthly", "yearly"]
    readonly property var repeatLabels: ["NONE", "DAILY", "WEEKLY", "MONTHLY", "YEARLY"]
    readonly property bool timed: timeField.text.trim() !== ""
    readonly property bool editing: eventId !== ""

    signal closed()

    visible: false

    function begin() {
        errorText = "";
        deleteArmed = false;
        visible = true;
        titleField.textInput.forceActiveFocus();
    }

    function openNew(dateStr) {
        eventId = "";
        titleField.text = "";
        timeField.text = "";
        dateField.text = dateStr;
        noteEdit.text = "";
        remindIdx = 0;
        repeatIdx = 0;
        begin();
    }

    function openEdit(ev) {
        eventId = ev.id;
        titleField.text = ev.title;
        timeField.text = ev.time;
        dateField.text = ev.date;
        noteEdit.text = ev.note;
        remindIdx = Math.max(0, remindValues.indexOf(ev.remind));
        repeatIdx = Math.max(0, repeatValues.indexOf(ev.repeat));
        begin();
    }

    function close() {
        visible = false;
        closed();
    }

    function save() {
        if (TimeBridge.busy) return;
        errorText = "";
        const t = timeField.text.trim();
        const remind = t === "" ? -1 : remindValues[remindIdx];
        const rep = repeatValues[repeatIdx];
        if (editing)
            TimeBridge.updateEvent(eventId, dateField.text.trim(), t, titleField.text.trim(), noteEdit.text.trim(), remind, rep);
        else
            TimeBridge.addEvent(dateField.text.trim(), t, titleField.text.trim(), noteEdit.text.trim(), remind, rep);
    }

    function askDelete() {
        if (!deleteArmed) {
            deleteArmed = true;
            armTimer.restart();
        } else {
            armTimer.stop();
            deleteArmed = false;
            TimeBridge.deleteEvent(eventId);
        }
    }

    Connections {
        target: TimeBridge
        function onOpDone(ok, message) {
            if (!form.visible) return;
            if (ok) form.close();
            else form.errorText = message;
        }
    }

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: form.deleteArmed = false
    }

    Shortcut {
        sequences: ["Ctrl+Return", "Ctrl+Enter"]
        enabled: form.visible
        onActivated: form.save()
    }

    //--- small building blocks
    component Field: Item {
        id: fld
        property string label: ""
        property string hint: ""
        property Item nextItem: null
        property Item prevItem: null
        property alias text: ti.text
        property alias textInput: ti
        signal accepted()
        signal escaped()
        height: 50

        Text {
            text: fld.label
            color: Theme.textMuted
            font.family: "monospace"
            font.pixelSize: 10
            font.letterSpacing: 1
        }
        Rectangle {
            y: 16
            width: parent.width
            height: 32
            color: Theme.field
            border.color: ti.activeFocus ? Theme.textMain : Theme.border
            border.width: 1

            TextInput {
                id: ti
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.textMain
                selectionColor: Theme.textMain
                selectedTextColor: Theme.barBg
                font.family: "monospace"
                font.pixelSize: 13
                clip: true
                selectByMouse: true
                KeyNavigation.tab: fld.nextItem
                KeyNavigation.backtab: fld.prevItem
                Keys.onReturnPressed: fld.accepted()
                Keys.onEnterPressed: fld.accepted()
                Keys.onEscapePressed: fld.escaped()
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                visible: ti.text === ""
                text: fld.hint
                color: Theme.faint
                font.family: "monospace"
                font.pixelSize: 13
            }
        }
    }

    component Btn: HudButton {}

    //--- layout
    Rectangle {
        anchors.fill: parent
        color: Theme.barBg
    }
    //absorber so clicks never reaches the calendar underneath
    MouseArea { anchors.fill: parent }

    Column {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        Text {
            text: form.editing ? "EDIT EVENT" : "NEW EVENT"
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 15
            font.weight: Font.Bold
            font.letterSpacing: 2
        }

        Field {
            id: titleField
            width: parent.width
            label: "TITLE"
            nextItem: timeField.textInput
            prevItem: noteEdit
            onAccepted: form.save()
            onEscaped: form.close()
        }

        Row {
            spacing: 12
            Field {
                id: timeField
                width: (form.width - 12) / 2
                label: "TIME (HH:MM)"
                hint: "all day"
                nextItem: dateField.textInput
                prevItem: titleField.textInput
                onAccepted: form.save()
                onEscaped: form.close()
            }
            Field {
                id: dateField
                width: (form.width - 12) / 2
                label: "DATE (YYYY-MM-DD)"
                nextItem: noteEdit
                prevItem: timeField.textInput
                onAccepted: form.save()
                onEscaped: form.close()
            }
        }

        Item {
            width: parent.width
            height: 128

            Text {
                text: "NOTE"
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }
            Rectangle {
                y: 16
                width: parent.width
                height: 110
                color: Theme.field
                border.color: noteEdit.activeFocus ? Theme.textMain : Theme.border
                border.width: 1

                TextEdit {
                    id: noteEdit
                    anchors.fill: parent
                    anchors.margins: 8
                    color: Theme.textMain
                    selectionColor: Theme.textMain
                    selectedTextColor: Theme.barBg
                    font.family: "monospace"
                    font.pixelSize: 12
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    clip: true
                    KeyNavigation.priority: KeyNavigation.BeforeItem
                    KeyNavigation.tab: titleField.textInput
                    KeyNavigation.backtab: dateField.textInput
                    Keys.onEscapePressed: form.close()
                }
            }
        }

        Row {
            spacing: 12

            Rectangle {
                width: (form.width - 12) / 2
                height: 30
                color: (remindMouse.containsMouse && form.timed) ? Theme.surface : "transparent"
                border.color: Theme.border
                border.width: 1
                opacity: form.timed ? 1 : 0.4

                Text {
                    anchors.centerIn: parent
                    text: "REMIND: " + (form.timed ? form.remindLabels[form.remindIdx] : "N/A")
                    color: Theme.textMain
                    font.family: "monospace"
                    font.pixelSize: 11
                }
                MouseArea {
                    id: remindMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: form.timed
                    cursorShape: Qt.PointingHandCursor
                    onClicked: form.remindIdx = (form.remindIdx + 1) % form.remindLabels.length
                }
            }

            Rectangle {
                width: (form.width - 12) / 2
                height: 30
                color: repeatMouse.containsMouse ? Theme.surface : "transparent"
                border.color: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "REPEAT: " + form.repeatLabels[form.repeatIdx]
                    color: Theme.textMain
                    font.family: "monospace"
                    font.pixelSize: 11
                }
                MouseArea {
                    id: repeatMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: form.repeatIdx = (form.repeatIdx + 1) % form.repeatLabels.length
                }
            }
        }

        Text {
            width: parent.width
            visible: form.errorText !== ""
            text: form.errorText
            color: Theme.hudHot
            wrapMode: Text.Wrap
            font.family: "monospace"
            font.pixelSize: 11
        }

        Row {
            spacing: 10
            Btn {
                label: TimeBridge.busy ? "..." : "SAVE"
                primary: true
                onClicked: form.save()
            }
            Btn {
                label: "CANCEL"
                onClicked: form.close()
            }
            Btn {
                visible: form.editing
                label: form.deleteArmed ? "SURE?" : "DELETE"
                danger: true
                onClicked: form.askDelete()
            }
        }
    }

    Text {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: "CTRL+ENTER SAVE    ESC CANCEL    TAB NEXT FIELD"
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }
}