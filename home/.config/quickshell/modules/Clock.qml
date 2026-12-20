import QtQuick

//--- CLOCK ---------------------------------
//Transparent, text-only - no shape/background, as per my idea
//12-hrs format, computed manually in JS rather than relying on Qt's "hh" date-format token, which silently stays 24-hrs unless an AM/PM token is also present in the same format string
Item {
    id: root
    width: 30
    height: 40

    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    readonly property int hour12: {
        let h = now.getHours() % 12;
        return h === 0 ? 12 : h;
    }
    readonly property string hourStr:   hour12.toString().padStart(2, '0')
    readonly property string minuteStr: now.getMinutes().toString().padStart(2, '0')

    Column {
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hourStr
            color: Theme.barBotFg
            font.pixelSize: 13
            font.weight: Font.Bold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.minuteStr
            color: Theme.barBotFg
            font.pixelSize: 13
            font.weight: Font.Bold
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ClockBridge.toggle()
    }
}