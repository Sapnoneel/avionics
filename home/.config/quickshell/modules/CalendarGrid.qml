import QtQuick

//--- CALENDAR GRID ----------------------------------------------------
//Sunday-first month view, "selected" is the day the agenda (step 3) will show
Item {
    id: root

    property date today: new Date()
    property int viewYear: 2000
    property int viewMonth: 0
    property date selected: new Date()

    readonly property var monthNames: ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
    readonly property var dayNames: ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
    readonly property var dayNamesLong: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property int firstOffset: new Date(viewYear, viewMonth, 1).getDay()
    readonly property real cellW: width / 7
    readonly property bool formOpen: evForm.visible
    signal requestBodyFocus()

    readonly property string selectedLabel: dayNamesLong[selected.getDay()] + " " + selected.getDate() + " " + monthNames[selected.getMonth()].substring(0, 3) + " " + selected.getFullYear()

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }

    function showMonthOf(d) {
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function shiftMonth(delta) {
        showMonthOf(new Date(viewYear, viewMonth + delta, 1));
    }

    function goToday() {
        today = new Date();
        selected = new Date(today.getFullYear(), today.getMonth(), today.getDate());
        showMonthOf(selected);
    }

    function moveSelected(days) {
        let d = new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() + days);
        selected = d;
        showMonthOf(d);
    }

    function moveSelectedMonth(delta) {
        let t = new Date(selected.getFullYear(), selected.getMonth() + delta, 1);
        let last = new Date(t.getFullYear(), t.getMonth() + 1, 0).getDate();
        selected = new Date(t.getFullYear(), t.getMonth(), Math.min(selected.getDate(), last));
        showMonthOf(selected);
    }

    function newEvent() {
        evForm.openNew(TimeBridge.dateKey(selected));
    }

    function closeForm() {
        if (evForm.visible) evForm.close();
    }

    Component.onCompleted: goToday()

    //keeps "today" correct across midnight
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.today = new Date()
    }

    //small bordered button used for the nav arrows and TODAY
    component NavButton: HudButton {
        width: 32
        height: 28
        fontSize: 13
        letterSpacing: 0
    }

    //--- header: < MONTH YEAR >
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32

        NavButton {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            label: "<"
            onClicked: root.shiftMonth(-1)
        }
        Text {
            anchors.centerIn: parent
            text: root.monthNames[root.viewMonth] + " " + root.viewYear
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 15
            font.weight: Font.Bold
            font.letterSpacing: 2
        }
        NavButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: ">"
            onClicked: root.shiftMonth(1)
        }
    }

    //--- weekday names
    Row {
        id: weekRow
        anchors.top: header.bottom
        anchors.topMargin: 12
        Repeater {
            model: 7
            delegate: Text {
                required property int index
                width: root.cellW
                horizontalAlignment: Text.AlignHCenter
                text: root.dayNames[index]
                color: index === 0 ? Theme.hudHot : Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 11
                font.letterSpacing: 1
            }
        }
    }

    //--- 6x7 day grid
    Grid {
        id: grid
        anchors.top: weekRow.bottom
        anchors.topMargin: 6
        columns: 7

        Repeater {
            model: 42
            delegate: Item {
                id: cell
                required property int index
                readonly property date cellDate: new Date(root.viewYear, root.viewMonth, 1 - root.firstOffset + index)
                readonly property bool inMonth: cellDate.getMonth() === root.viewMonth
                readonly property bool isToday: root.sameDay(cellDate, root.today)
                readonly property bool isSel: root.sameDay(cellDate, root.selected)
                readonly property int evCount: TimeBridge.eventsFor(cellDate).length
                width: root.cellW
                height: 40

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: cell.isSel ? Theme.textMain : (cellMouse.containsMouse ? Theme.surface : "transparent")
                    border.color: (cell.isToday && !cell.isSel) ? Theme.textMain : "transparent"
                    border.width: 1
                }
                Text {
                    anchors.centerIn: parent
                    text: cell.cellDate.getDate()
                    color: cell.isSel ? Theme.barBg : (cell.inMonth ? Theme.textMain : Theme.faint)
                    font.family: "monospace"
                    font.pixelSize: 13
                    font.weight: cell.isToday ? Font.Bold : Font.Normal
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    spacing: 3
                    Repeater {
                        model: Math.min(cell.evCount, 3)
                        delegate: Rectangle {
                            width: 4
                            height: 4
                            color: cell.isSel ? Theme.barBg : Theme.hudHot
                        }
                    }
                }
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selected = cell.cellDate;
                        root.showMonthOf(cell.cellDate);
                    }
                }
            }
        }
    }

    //--- footer: selected date  + TODAY
    Item {
        id: footer
        anchors.top: grid.bottom
        anchors.topMargin: 14
        anchors.left: parent.left
        anchors.right: parent.right
        height: 28

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.selectedLabel
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 13
            font.letterSpacing: 1
        }
        NavButton {
            anchors.right: todayBtn.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 72
            label: "+ EVENT"
            onClicked: root.newEvent()
        }
        NavButton {
            id: todayBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 64
            label: "TODAY"
            onClicked: root.goToday()
        }
    }

    //--- agenda for the selected day
    ListView {
        id: agenda
        anchors.top: footer.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: TimeBridge.eventsFor(root.selected)

        delegate: Item {
            id: row
            required property var modelData
            width: agenda.width
            height: 30

            Rectangle {
                anchors.fill: parent
                color: rowMouse.containsMouse ? Theme.field : "transparent"
            }

            Text {
                id: tm
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                text: row.modelData.time !== "" ? row.modelData.time : "ALL DAY"
                color: row.modelData.time !== "" ? Theme.textMain : Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 12
            }
            Text {
                anchors.left: tm.right
                anchors.right: rp.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.title
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            Text {
                id: rp
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.repeat !== "none" ? row.modelData.repeat.toUpperCase() : ""
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 9
                font.letterSpacing: 1
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.surface
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: evForm.openEdit(row.modelData)
            }
        }
    }

    Text {
        anchors.top: footer.bottom
        anchors.topMargin: 18
        anchors.horizontalCenter: parent.horizontalCenter
        visible: agenda.count === 0
        text: "NO EVENTS"
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: 2
    }

    EventForm {
        id: evForm
        anchors.fill: parent
        z: 10
        onClosed: root.requestBodyFocus()
    }
}