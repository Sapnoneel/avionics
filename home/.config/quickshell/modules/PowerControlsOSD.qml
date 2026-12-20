import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: powerOSD

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property bool open: PowerControlsBridge.menuVisible

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close fade plays
    visible: open || shell.opacity > 0.01

    IpcHandler {
        target: "powercontrols"

        function toggle(): void { PowerControlsBridge.toggle() }
        function open(): void   { PowerControlsBridge.open() }
        function close(): void  { PowerControlsBridge.close() }
    }

    Process {
        id: actionProcess
    }

    function runCommand(cmdArray) {
        actionProcess.running = false
        actionProcess.command = cmdArray
        actionProcess.running = true
    }

    //--- CAROUSEL DATA MODEL ----------------------------------------------
    property var options: [
        { key: "shutdown", label: "SHUTDOWN", locked: false },
        { key: "restart",  label: "RESTART",  locked: false },
        { key: "sleep",    label: "SLEEP",    locked: false },
        { key: "lock",     label: "LOCK",     locked: false }
    ]
    property int currentIndex: 0
    property int confirmedIndex: -1
    property string lastAction: ""
    property bool revealing: false

    function cycleNext() { if (!revealing) currentIndex = (currentIndex + 1) % options.length }
    function cyclePrev() { if (!revealing) currentIndex = (currentIndex - 1 + options.length) % options.length }

    //side a slot rests on while inactive: +1 = right (comes from / leaves to the right), -1 = left
    function slotDir(i) {
        var r = (i - currentIndex + options.length) % options.length
        return r <= options.length / 2 ? 1 : -1
    }

    function confirmSelection() {
        if (revealing) return
        var opt = options[currentIndex]
        if (opt.locked) {
            lastAction = opt.label + " - not configured yet"
            return
        }
        confirmedIndex = currentIndex
        revealing = true
        revealSequence.start()
    }

    function executeAction() {
        var opt = options[confirmedIndex]
        if (opt.key === "shutdown") runCommand(["systemctl", "poweroff"])
        else if (opt.key === "restart") runCommand(["systemctl", "reboot"])
        else if (opt.key === "sleep") runCommand(["sh", "-c", "sleep 0.35 && systemctl suspend"])
        else if (opt.key === "lock") runCommand(["sh", "-c", "sleep 0.35 && qs ipc call lock engage"])
        PowerControlsBridge.close()
    }

    function cancelMenu() { if (!revealing) PowerControlsBridge.close() }

    function initMenu() {
        revealSequence.stop()
        currentIndex = 0
        lastAction = ""
        revealing = false
        dimOverlay.opacity = 1
        circuitBoard.opacity = 0
        circuitBoard.glowRadius = 0
        confirmedIconWrapper.opacity = 0
        confirmedIconWrapper.scale = 0.6
    }

    onOpenChanged: if (open) initMenu()

    //everything fades together on open/close
    Item {
        id: shell
        anchors.fill: parent
        opacity: powerOSD.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: powerOSD.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: powerOSD.open ? Theme.curveOut : Theme.curveIn
            }
        }

        CircuitBoard {
            id: circuitBoard
            anchors.fill: parent
            opacity: 0
        }

        Item {
            id: confirmedIconWrapper
            anchors.centerIn: parent
            width: 200
            height: 160
            opacity: 0

            PowerIcon {
                anchors.centerIn: parent
                visible: powerOSD.confirmedIndex === 0
                active: visible
            }
            RestartIcon {
                anchors.centerIn: parent
                visible: powerOSD.confirmedIndex === 1
                active: visible
            }
            SleepIcon {
                anchors.centerIn: parent
                visible: powerOSD.confirmedIndex === 2
                active: visible
            }
            LockIcon {
                anchors.centerIn: parent
                visible: powerOSD.confirmedIndex === 3
                active: visible
            }
        }

        Rectangle {
            id: dimOverlay
            anchors.fill: parent
            color: "#cc000000"     //placeholder dim overlay, not final visuals
            opacity: 1
            focus: powerOSD.visible  //grabs QML-level key focus while the window is open

            Column {
                id: content
                anchors.centerIn: parent
                spacing: 16
                scale: powerOSD.open ? 1 : Theme.popScale

                Behavior on scale {
                    NumberAnimation {
                        duration: powerOSD.open ? Theme.durSlow : Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: powerOSD.open ? Theme.curveOut : Theme.curveIn
                    }
                }

                //icon + label of the current option; neighbours slide in/out in the direction of travel
                Item {
                    id: carousel
                    width: 480
                    height: 230
                    anchors.horizontalCenter: parent.horizontalCenter

                    SlideView {
                        anchors.fill: parent
                        active: powerOSD.currentIndex === 0
                        dir: powerOSD.slotDir(0)
                        Item {
                            id: box0
                            width: 280
                            height: 160
                            anchors.horizontalCenter: parent.horizontalCenter
                            PowerIcon { anchors.centerIn: parent; active: visible }
                        }
                        Text {
                            y: 176
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "< " + powerOSD.options[0].label + " >"
                            color: powerOSD.options[0].locked ? "#888888" : "white"
                            font.pixelSize: 40
                        }
                    }

                    SlideView {
                        anchors.fill: parent
                        active: powerOSD.currentIndex === 1
                        dir: powerOSD.slotDir(1)
                        Item {
                            id: box1
                            width: 200
                            height: 160
                            anchors.horizontalCenter: parent.horizontalCenter
                            RestartIcon { anchors.centerIn: parent; active: visible }
                        }
                        Text {
                            y: 176
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "< " + powerOSD.options[1].label + " >"
                            color: powerOSD.options[1].locked ? "#888888" : "white"
                            font.pixelSize: 40
                        }
                    }

                    SlideView {
                        anchors.fill: parent
                        active: powerOSD.currentIndex === 2
                        dir: powerOSD.slotDir(2)
                        Item {
                            id: box2
                            width: 200
                            height: 160
                            anchors.horizontalCenter: parent.horizontalCenter
                            SleepIcon { anchors.centerIn: parent; active: visible }
                        }
                        Text {
                            y: 176
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "< " + powerOSD.options[2].label + " >"
                            color: powerOSD.options[2].locked ? "#888888" : "white"
                            font.pixelSize: 40
                        }
                    }

                    SlideView {
                        anchors.fill: parent
                        active: powerOSD.currentIndex === 3
                        dir: powerOSD.slotDir(3)
                        Item {
                            id: box3
                            width: 200
                            height: 160
                            anchors.horizontalCenter: parent.horizontalCenter
                            LockIcon { anchors.centerIn: parent; active: visible }
                        }
                        Text {
                            y: 176
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "< " + powerOSD.options[3].label + " >"
                            color: powerOSD.options[3].locked ? "#888888" : "white"
                            font.pixelSize: 40
                        }
                    }
                }

                Text {
                    text: powerOSD.lastAction
                    color: "#66ccff"
                    font.pixelSize: 18
                    visible: powerOSD.lastAction.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "← → cycle    Enter confirm   Esc cancel  scroll/RMB/LMB also works"
                    color: "#aaaaaa"
                    font.pixelSize: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !powerOSD.revealing
                }
            }

            Keys.onEscapePressed: powerOSD.cancelMenu()
            Keys.onLeftPressed:   powerOSD.cyclePrev()
            Keys.onRightPressed:  powerOSD.cycleNext()
            Keys.onReturnPressed: powerOSD.confirmSelection()
            Keys.onEnterPressed:  powerOSD.confirmSelection()

            MouseArea {
                anchors.fill: parent
                enabled: powerOSD.open
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onWheel: (wheel) => {
                    if (wheel.angleDelta.y > 0) powerOSD.cyclePrev()
                    else powerOSD.cycleNext()
                }
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) powerOSD.confirmSelection()
                    else powerOSD.cancelMenu()
                }
            }
        }
    }

    SequentialAnimation {
        id: revealSequence

        NumberAnimation {
            target: dimOverlay
            property: "opacity"
            to: 0
            duration: 400
            easing.type: Easing.OutQuad
        }
        ParallelAnimation {
            NumberAnimation {
                target: circuitBoard
                property: "opacity"
                to: 1
                duration: 200
            }
            NumberAnimation {
                target: circuitBoard
                property: "glowRadius"
                from: 0
                to: 2400
                duration: 600
            }
            NumberAnimation {
                target: confirmedIconWrapper
                property: "opacity"
                to: 1
                duration: 200
            }
            NumberAnimation {
                target: confirmedIconWrapper
                property: "scale"
                from: 0.6
                to: 1.15
                duration: 350
                easing.type: Easing.OutBack
            }
        }
        NumberAnimation {
            target: confirmedIconWrapper
            property: "scale"
            to: 1.0
            duration: 150
        }
        PauseAnimation { duration: 100 }
        ScriptAction { script: powerOSD.executeAction() }
    }
}