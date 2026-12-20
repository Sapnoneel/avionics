import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    IpcHandler {
        target: "clock"
        function toggle(): void { ClockBridge.toggle() }
        function open(): void { ClockBridge.open = true }
        function close(): void { ClockBridge.close() }
        function calendar(): void { ClockBridge.openTab("calendar") }
        function tools(): void { ClockBridge.openTab("tools") }
        function alarms(): void { ClockBridge.openTab(0) }
        function timer(): void { ClockBridge.openTool(1) }
        function stopwatch(): void { ClockBridge.openTool(2) }
        function pomodoro(): void { ClockBridge.openTool(3) }
        function countdown(): void { ClockBridge.openTool(4) }
        function settings(): void { ClockBridge.openTab("settings") }
    }

    PanelWindow {
        id: win
        readonly property bool open: ClockBridge.open
        //stay mapped while the close animation plays
        visible: open || body.opacity > 0.01
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        //always opens on today
        function initPanel() {
            cal.closeForm();
            cal.goToday();
            TimeBridge.refresh();
            TimeBridge.refreshTimers();
            TimeBridge.refreshAlarms();
            TimeBridge.refreshCountdowns();
            TimeBridge.refreshPomodoro();
            TimeBridge.refreshSettings();
        }
        onVisibleChanged: if (visible && open) initPanel()
        onOpenChanged: if (open && visible) initPanel()

        //outside click closes
        MouseArea {
            anchors.fill: parent
            onClicked: ClockBridge.close()
            enabled: win.open
        }

        Item {
            id: body
            width: 420
            height: 580
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            opacity: win.open ? 1 : 0
            scale: win.open ? 1 : Theme.popScale
            transformOrigin: Item.BottomLeft
            transform: Translate {
                y: win.open ? 0 : 12
                Behavior on y {
                    NumberAnimation {
                        duration: win.open ? Theme.durSlow : Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }
            focus: win.open

            readonly property bool onCalendar: ClockBridge.tab === "calendar"
            readonly property var tabOrder: ["calendar", "tools", "settings"]
            readonly property int tabIdx: tabOrder.indexOf(ClockBridge.tab)

            Keys.enabled: !cal.formOpen
            Keys.onEscapePressed: ClockBridge.close()
            Keys.onTabPressed: {
                const order = ["calendar", "tools", "settings"];
                ClockBridge.tab = order[(order.indexOf(ClockBridge.tab) + 1) % order.length];
            }
            Keys.onLeftPressed: if (onCalendar) cal.moveSelected(-1)
            Keys.onRightPressed: if (onCalendar) cal.moveSelected(1)
            Keys.onUpPressed: if (onCalendar) cal.moveSelected(-7)
            Keys.onDownPressed: if (onCalendar) cal.moveSelected(7)
            Keys.onReturnPressed: if (onCalendar) cal.newEvent()
            Keys.onEnterPressed: if (onCalendar) cal.newEvent()
            Keys.onPressed: (event) => {
                if (!onCalendar) return;
                if (event.key === Qt.Key_PageUp) {
                    cal.moveSelectedMonth(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown) {
                    cal.moveSelectedMonth(1);
                    event.accepted = true;
                }
            }

            //absorber so clicks inside the panel doesn't close it
            MouseArea { anchors.fill: parent }

            NotificationFrame {
                anchors.fill: parent
                baseColor: Theme.barBg
                accentColor: Theme.border
                glowColor: Theme.textMain
            }

            ClockTabs {
                id: tabs
                anchors.top: parent.top
                anchors.topMargin: 16
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                locked: cal.formOpen
            }

            SlideView {
                active: body.tabIdx === 0
                dir: body.tabIdx > 0 ? -1 : 1
                anchors.top: tabs.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20

                CalendarGrid {
                    id: cal
                    anchors.fill: parent
                    onRequestBodyFocus: body.forceActiveFocus()
                }
            }

            SlideView {
                active: body.tabIdx === 1
                dir: body.tabIdx > 1 ? -1 : 1
                anchors.top: tabs.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20

                ToolsView {
                    anchors.fill: parent
                    onRequestBodyFocus: body.forceActiveFocus()
                }
            }

            SlideView {
                active: body.tabIdx === 2
                dir: 1
                anchors.top: tabs.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                
                SettingsView {
                    anchors.fill: parent
                }
            }
        }
    }

    Component.onCompleted: {
        TimeBridge.refresh();
        TimeBridge.refreshTimers();
        TimeBridge.refreshAlarms();
        TimeBridge.refreshCountdowns();
        TimeBridge.refreshPomodoro();
        TimeBridge.refreshSettings();
    }
}