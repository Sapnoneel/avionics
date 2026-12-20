import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

//--- NOTIFICATION CENTER ------------------------------------------------------------------
//Transparent full-screen host; the panel (`body`) sits bottom-left near the tray icon
//Outside click or Esc closes; Newest first; DND + CLEAR in the header
PanelWindow {
    id: win

    readonly property int panelW: 380
    readonly property int panelH: 540
    readonly property bool open: NotificationsBridge.historyVisible
    property real nowMs: Date.now()
    property bool clearArmed: false

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close animation plays
    visible: open || body.opacity > 0.01

    IpcHandler {
        target: "notifcenter"

        function toggle(): void { NotificationsBridge.toggleHistory() }
        function open(): void { NotificationsBridge.historyVisible = true }
        function close(): void { NotificationsBridge.historyVisible = false }
        function dnd(): void { NotificationsBridge.dnd = !NotificationsBridge.dnd }
        function clear(): void { NotificationsBridge.clearAll() }
    }

    onOpenChanged: {
        if (open) {
            clearArmed = false
            nowMs = Date.now()
            list.currentIndex = 0
        }
    }

    //keeps the "5M AGO" texts fresh while open
    Timer {
        interval: 30000
        running: win.open
        repeat: true
        triggeredOnStart: true
        onTriggered: win.nowMs = Date.now()
    }
    Timer {
        id: armTimer
        interval: 3000
        onTriggered: win.clearArmed = false
    }

    //--- helpers / actions ---------------------------------------------------------
    function relTime(ms) {
        var s = Math.max(0, Math.floor((nowMs - ms) / 1000))
        if (s < 45) return "NOW"
        var m = Math.max(1, Math.floor(s / 60))
        if (m < 60) return m + "M AGO"
        var h = Math.floor(m / 60)
        if (h < 24) return h + "H AGO"
        return Math.floor(h / 24) + "D AGO"
    }

    function dayLabel(key) {
        if (key === NotificationsBridge.dayKeyOf(nowMs)) return "TODAY"
        if (key === NotificationsBridge.dayKeyOf(nowMs - 86400000)) return "YESTERDAY"
        var p = key.split("-")
        return Qt.formatDate(new Date(+p[0], +p[1] - 1, +p[2]), "dd d MMM").toUpperCase()
    }

    function moveSel(d) {
        if (list.count === 0) return
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + d))
    }

    function openId(id) {
        NotificationsBridge.openNotification(id)
        NotificationsBridge.dismiss(id)
        NotificationsBridge.closeHistory()
    }

    function openSel() {
        if (list.currentIndex < 0 || list.currentIndex >= list.count) return
        openId(NotificationsBridge.historyModel.get(list.currentIndex).notifId)
    }

    function dismissSel() {
        if (list.currentIndex < 0 || list.currentIndex >= list.count) return
        NotificationsBridge.dismiss(NotificationsBridge.historyModel.get(list.currentIndex).notifId)
    }

    //--- small building blocks ----------------------------------------------------------------------
    component Chip: Rectangle {
        id: ch
        property string label: ""
        property bool on: false
        property bool alert: false
        signal clicked()
        width: chText.implicitWidth + 16
        height: 20
        color: on ? Theme.hudSel : (chMouse.containsMouse ? Theme.hudSel : Theme.hudBg)
        border.width: 1
        border.color: alert ? Theme.hudHot : (on ? Theme.hudText : Theme.hud)
        Behavior on color { ColorAnimation { duration: Theme.durFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

        Text {
            id: chText
            anchors.centerIn: parent
            text: ch.label
            font.family: "monospace"
            font.pixelSize: 10
            color: ch.alert ? Theme.hudHot : Theme.hudText
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
        }
        MouseArea {
            id: chMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ch.clicked()
        }
    }

    component IconBtn: Rectangle {
        id: ib
        property string label: ""
        signal clicked()
        width: 22
        height: 22
        color: ibMouse.containsMouse ? Theme.hudSel : Theme.hudBg
        border.width: 1
        border.color: ibMouse.containsMouse ? Theme.hudText : Theme.hud
        Behavior on color { ColorAnimation { duration: Theme.durFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

        Text {
            anchors.centerIn: parent
            text: ib.label
            color: Theme.hudText
            font.pixelSize: 11
            font.family: "monospace"
        }
        MouseArea {
            id: ibMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.clicked()
        }
    }

    //--- outside click closes -------------------------------------
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: NotificationsBridge.closeHistory()
    }

    //--- PANEL ----------------------------------------------------------------------------
    Item {
        id: body
        width: win.panelW
        height: win.panelW
        anchors.left: parent.left
        anchors.leftMargin: 45
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 150
        focus: win.open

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

        Keys.onEscapePressed: NotificationsBridge.closeHistory()
        Keys.onUpPressed: win.moveSel(-1)
        Keys.onDownPressed: win.moveSel(1)
        Keys.onReturnPressed: win.openSel()
        Keys.onEnterPressed: win.openSel()
        Keys.onDeletePressed: win.dismissSel()

        NotificationFrame {
            anchors.fill: parent
            accentColor: Theme.hud
            glowColor: Theme.hudMute
        }

        //swallow clicks on empty panel areas so they don't reach the backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Item {
            anchors.fill: parent
            anchors.margins: 14

            //--- header ------------------------------
            Item {
                id: header
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 26

                Text {
                    id: title
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "NOTIFICATIONS"
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.hudText
                }
                Text {
                    anchors.left: title.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: NotificationsBridge.historyModel.count + " ITEMS"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: Theme.hud
                }

                Chip {
                    id: clearChip
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: win.clearArmed ? "CONFIRM CLEAR?" : "CLEAR"
                    alert: win.clearArmed
                    onClicked: {
                        if (win.clearArmed) {
                            win.clearArmed = false
                            armTimer.stop()
                            NotificationsBridge.clearAll()
                        } else if (NotificationsBridge.historyModel.count > 0) {
                            win.clearArmed = true
                            armTimer.restart()
                        }
                    }
                }
                Chip {
                    anchors.right: clearChip.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    label: NotificationsBridge.dnd ? "DND ON" : "DND"
                    on: NotificationsBridge.dnd
                    onClicked: NotificationsBridge.dnd = !NotificationsBridge.dnd
                }
            }

            //--- footer -------------------------------------------------------------------
            Item {
                id: footer
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 14

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↑↓ select · ↵ open · del dismiss · esc close"
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hudSub
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (list.count === 0 ? 0 : list.currentIndex + 1) + "/" + list.count
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hud
                }
            }

            //--- list --------------------------------------------------------------------------
            ListView {
                id: list
                anchors.top: header.bottom
                anchors.topMargin: 10
                anchors.bottom: footer.top
                anchors.bottomMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                clip: true
                spacing: 6
                model: NotificationsBridge.historyModel
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false

                onCurrentIndexChanged: {
                    if (currentIndex <= 0) positionViewAtBeginning()
                    else positionViewAtIndex(currentIndex, ListView.Contain)
                }

                section.property: "dayKey"
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    id: sec
                    required property string section
                    width: ListView.view.width
                    height: 24

                    Text {
                        id: secLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.dayLabel(sec.section)
                        font.family: "monospace"
                        font.pixelSize: 9
                        font.letterSpacing: 2
                        color: Theme.hudSub
                    }
                    Rectangle {
                        anchors.left: secLabel.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 1
                        color: Theme.hudLine
                    }
                }

                onCountChanged: if (currentIndex >= count) currentIndex = Math.max(0, count - 1)

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"; from: 0; to: 1
                            duration: Theme.durNormal
                        }
                        NumberAnimation {
                            property: "x"; from: -24; to: 0
                            duration: Theme.durNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveOut
                        }
                    }
                }
                remove: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"; to: 0
                            duration: Theme.durFast
                        }
                        NumberAnimation {
                            property: "x"; to: 40
                            duration: Theme.durFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveIn
                        }
                    }
                }
                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: Theme.durNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }

                delegate :Item {
                    id: row
                    width: ListView.view.width
                    height: card.implicitHeight + 20

                    readonly property int nid: model.notifId
                    readonly property bool sel: ListView.isCurrentItem
                    readonly property bool hot: sel || rowArea.containsMouse
                    readonly property bool crit: model.urgency === NotificationUrgency.Critical
                    readonly property var acts: JSON.parse(model.actionsJson)
                    readonly property bool longBody: model.body.length > 90

                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.durNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveOut
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: row.sel ? Theme.hudSel : Theme.hudBg
                        border.width: 1
                        border.color: row.crit ? Theme.hudHot : (row.sel ? Theme.hudText : Theme.hudLine)
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durFast } }
                    }
                    //critical marker bar
                    Rectangle {
                        visible: row.crit
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        color: Theme.hudHot
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: list.currentIndex = index
                        onClicked: win.openId(row.nid)
                    }

                    Column {
                        id: card
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        spacing: 8

                        Row {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                width: 34
                                height: 34
                                color: Theme.hudDeep
                                border.color: Theme.hud
                                border.width: 1

                                Image {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    source: model.image
                                }
                            }

                            Column {
                                width: parent.width - 44
                                spacing: 3

                                Text {
                                    width: parent.width - 54
                                    text: model.appName.toUpperCase() + " · " + win.relTime(model.receivedAt)
                                    font.family: "monospace"
                                    font.pixelSize: 9
                                    color: Theme.hud
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: model.summary
                                    font.bold: true
                                    font.pixelSize: 12
                                    color: Theme.hudText
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    visible: model.body.length > 0
                                    text: model.body
                                    font.pixelSize: 11
                                    color: Theme.hudBody
                                    wrapMode: Text.Wrap
                                    maximumLineCount: model.expanded ? -1 : 2
                                    elide: model.expanded ? Text.ElideNone : Text.ElideRight
                                }
                            }
                        }

                        Row {
                            id: actRow
                            width: parent.width
                            spacing: 6
                            visible: row.acts.length > 0

                            Repeater {
                                model: row.acts
                                delegate: Rectangle {
                                    id: actBtn
                                    required property var modelData
                                    width: (actRow.width - actRow.spacing * (row.acts.length - 1)) / row.acts.length
                                    height: 24
                                    color: actMouse.containsMouse ? Theme.hudSel : Theme.hudBg
                                    border.color: actMouse.containsMouse ? Theme.hudText : Theme.hud
                                    border.width: 1
                                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                                    Behavior on border.color { ColorAnimation { duration: Theme.durFast } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: actBtn.modelData.text
                                        color: Theme.hudText
                                        font.pixelSize: 11
                                        font.family: "monospace"
                                    }
                                    MouseArea {
                                        id: actMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            NotificationsBridge.invokeAction(row.nid, actBtn.modelData.identifier)
                                            NotificationsBridge.dismiss(row.nid)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    //hover buttons: expand (long bodies) + dismiss
                    Row {
                        z: 3
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        spacing: 4
                        opacity: row.hot ? 1 : 0
                        enabled: row.hot
                        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

                        IconBtn {
                            visible: row.longBody
                            label: model.expanded ? "⤡" : "⤢"
                            onClicked: NotificationsBridge.setHistoryExpanded(row.nid, !model.expanded)
                        }
                        IconBtn {
                            label: "✕"
                            onClicked: NotificationsBridge.dismiss(row.nid)
                        }
                    }
                }
            }

            //--- empty state -----------------------------------------------------
            Text {
                anchors.centerIn: list
                opacity: list.count === 0 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }
                text: NotificationsBridge.dnd ? "ALL CLEAR  ·  DND ON" : "ALL CLEAR"
                font.family: "monospace"
                font.pixelSize: 11
                font.letterSpacing: 2
                color: Theme.hudMute
            }
        }
    }
}