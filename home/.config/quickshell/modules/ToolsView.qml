import QtQuick

//--- TOOLS VIEW --------------------------------------------
//Sub-tabs for alarms / timer / stopwatch / pomodoro / countdown; content slides in the direction of travel
Item {
    id: root

    property int sub: ClockBridge.toolsSub
    signal requestBodyFocus()
    readonly property var subs: ["ALARMS", "TIMER", "STOPWATCH", "POMODORO", "COUNTDOWN"]

    //one slot per sub-tab: fills the stack, active only for its own index
    component Slot: SlideView {
        property int idx: 0
        anchors.fill: parent
        active: ClockBridge.toolsSub === idx
        dir: ClockBridge.toolsSub > idx ? -1 : 1
    }

    Row {
        id: subRow
        Repeater {
            model: root.subs
            delegate: HudButton {
                required property int index
                required property string modelData
                width: root.width / root.subs.length
                height: 28
                fontSize: 10
                label: modelData
                active: root.sub === index
                onClicked: ClockBridge.toolsSub = index
            }
        }
    }

    Item {
        id: stack
        anchors.top: subRow.bottom
        anchors.topMargin: 14
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        Slot {
            idx: 0
            AlarmsView {
                anchors.fill: parent
                onRequestBodyFocus: root.requestBodyFocus()
            }
        }
        Slot {
            idx: 1
            TimerView {
                anchors.fill: parent
                onRequestBodyFocus: root.requestBodyFocus()
            }
        }
        Slot {
            idx: 2
            StopwatchView {
                anchors.fill: parent
            }
        }
        Slot {
            idx: 3
            PomodoroView {
                anchors.fill: parent
            }
        }
        Slot {
            idx: 4
            CountdownsView {
                anchors.fill: parent
                onRequestBodyFocus: root.requestBodyFocus()
            }
        }
    }
}