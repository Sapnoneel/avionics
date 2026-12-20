import QtQuick

//--- PANEL TABS ---------------------------------------------------
//CALENDAR | TOOLS | SETTINGS header; state lives in ClockBridge.tab
//One underline glides between the tabs
Item {
    id: tabs
    height: 24

    //true while the event form is open (switching tabs would hide it)
    property bool locked: false
    readonly property var items: [
        { key: "calendar", label: "CALENDAR" },
        { key: "tools", label: "TOOLS" },
        { key: "settings", label: "SETTINGS" }
    ]
    readonly property int curIdx: {
        for (let i = 0; i < items.length; i++)
            if (items[i].key === ClockBridge.tab) return i;
        return 0;
    }

    Row {
        spacing: 26
        Repeater {
            id: rep
            model: tabs.items
            delegate: Item {
                id: t
                required property var modelData
                readonly property bool active: ClockBridge.tab === modelData.key
                width: lbl.implicitWidth
                height: tabs.height

                Text {
                    id: lbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: t.modelData.label
                    color: (t.active || tabMouse.containsMouse) ? Theme.textMain : Theme.textMuted
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    font.letterSpacing: 2
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !tabs.locked
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ClockBridge.tab = t.modelData.key
                }
            }
        }
    }

    //gliding underline (reading rep.count makes the binding re-run once the tabs exist)
    Rectangle {
        id: underline
        readonly property Item cur: rep.count > 0 ? rep.itemAt(tabs.curIdx) : null
        y: tabs.height - 2
        height: 2
        x: cur ? cur.x : 0
        width: cur ? cur.width : 0
        color: Theme.hudHot

        Behavior on x {
            NumberAnimation {
                duration: Theme.durPage
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveOut
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Theme.durPage
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveOut
            }
        }
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: "TAB"
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }
}