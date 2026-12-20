import QtQuick

//--- STOPWATCH VIEW -----------------------------------------------------------
Item {
    id: root

    readonly property var laps: StopwatchState.laps
    readonly property bool running: StopwatchState.running
    readonly property real elapsed: StopwatchState.elapsedMs
    readonly property real lastTotal: laps.length > 0 ? laps[laps.length - 1].total : 0
    readonly property var lapsRev: laps.slice().reverse()

    readonly property real bestSplit: {
        let b = -1;
        for (let i = 0; i < laps.length; i++) if (b < 0 || laps[i].split < b) b = laps[i].split;
        return b;
    }
    readonly property real worstSplit: {
        let w = -1;
        for (let i = 0; i < laps.length; i++) if (laps[i].split > w) w = laps[i].split;
        return w;
    }

    function fmt(ms) {
        ms = Math.max(0, Math.floor(ms));
        const cs = Math.floor((ms % 1000) / 10);
        const s = Math.floor(ms / 1000) % 60;
        const m = Math.floor(ms / 60000) % 60;
        const h = Math.floor(ms / 3600000);
        const p = (n) => (n < 10 ? "0" : "") + n;
        return (h > 0 ? h + ":" + p(m) : p(m)) + ":" + p(s) + "." + p(cs);
    }

    //tick fast only while visible
    onVisibleChanged: StopwatchState.fast = visible
    Component.onCompleted: StopwatchState.fast = visible

    Shortcut {
        sequence: "Space"
        enabled: root.visible && ClockBridge.toolsSub === 2
        onActivated: StopwatchState.toggle()
    }
    Shortcut {
        sequence: "L"
        enabled: root.visible && ClockBridge.toolsSub === 2
        onActivated: StopwatchState.lap()
    }
    Shortcut {
        sequence: "R"
        enabled: root.visible && ClockBridge.toolsSub === 2 && !StopwatchState.running
        onActivated: StopwatchState.reset()
    }

    component Btn: HudButton {
        height: 36
        letterSpacing: 2
    }

    //--- big time
    Text {
        id: big
        anchors.top: parent.top
        anchors.topMargin: 24
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.fmt(root.elapsed)
        color: root.running ? Theme.textMain : Theme.textMuted
        font.family: "monospace"
        font.pixelSize:46
        font.weight: Font.Bold
    }

    //current lap time
    Text {
        anchors.top: big.bottom
        anchors.topMargin: 2
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.laps.length > 0
        text: "LAP " + (root.laps.length + 1) + "   " + root.fmt(root.elapsed - root.lastTotal)
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 12
        font.letterSpacing: 1
    }

    //--- buttons
    Row {
        id: buttons
        anchors.top: big.bottom
        anchors.topMargin: 40
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        Btn {
            width: (root.width - 20) / 3
            primary: !root.running
            danger: root.running
            label: root.running ? "STOP" : "START"
            onClicked: StopwatchState.toggle()
        }
        Btn {
            width: (root.width - 20) / 3
            label: "LAP"
            dim: !root.running
            onClicked: StopwatchState.lap()
        }
        Btn {
            width: (root.width - 20) / 3
            label: "RESET"
            dim: root.running || (root.elapsed === 0 && root.laps.length === 0)
            onClicked: StopwatchState.reset()
        }
    }

    Text {
        anchors.top: buttons.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: "SPACE START/STOP    L LAP    R RESET"
        color: Theme.dim
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }

    //--- laps
    Item {
        id: lapHeader
        anchors.top: buttons.bottom
        anchors.topMargin: 34
        anchors.left: parent.left
        anchors.right: parent.right
        height: 18

        Text {
            anchors.left: parent.left
            text: "LAPS  " + root.laps.length
            color: Theme.textMuted
            font.family: "monospace"
            font.pixelSize: 10
        }
        Text {
            x: 110
            text: "SPLIT"
            color: Theme.textMuted
            font.family: "monospace"
            font.pixelSize: 10
            font.letterSpacing: 1
        }
        Text {
            anchors.right: parent.right
            text: "TOTAL"
            color: Theme.textMuted
            font.family: "monospace"
            font.pixelSize: 10
            font.letterSpacing: 1
        }
    }

    ListView {
        id: list
        anchors.top: lapHeader.bottom
        anchors.topMargin: 4
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.lapsRev

        delegate: Item {
            id: row
            required property var modelData
            readonly property bool isBest: root.laps.length >= 3 && modelData.split === root.bestSplit
            readonly property bool isWorst: root.laps.length >= 3 && modelData.split === root.worstSplit
            width: list.width
            height: 28

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: (row.modelData.n < 10 ? "0" : "") + row.modelData.n
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 12
            }
            Text {
                id: splitText
                x: 110
                anchors.verticalCenter: parent.verticalCenter
                text: root.fmt(row.modelData.split)
                color: row.isWorst ? Theme.hudHot : Theme.textMain
                font.family: "monospace"
                font.pixelSize: 14
                font.weight: row.isBest ? Font.Bold : Font.Normal
            }
            Text {
                anchors.left: splitText.right
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.isBest ? "BEST" : (row.isWorst ? "WORST" : "")
                color: row.isWorst ? Theme.hudHot : Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 9
                font.letterSpacing: 1
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.fmt(row.modelData.total)
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 12
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.surface
            }
        }
    }
}