import QtQuick

//Flat HUD text button; set confirmLabel to require a second click within 2.2s
Item {
    id: btn

    property string label: ""
    property string confirmLabel: ""
    property color base: "#b8b8cc"
    property color hot: "#ffffff"
    property bool armed: false
    signal activated()

    implicitWidth: t.implicitWidth + 16
    implicitHeight: 28

    Timer {
        id: disarm
        interval: 2200
        onTriggered: btn.armed = false
    }

    Text {
        id: t
        anchors.centerIn: parent
        text: btn.armed ? btn.confirmLabel : btn.label
        color: btn.armed ? "#ff5555" : (ma.containsMouse ? btn.hot : btn.base)
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 13
        font.letterSpacing: 3
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (btn.confirmLabel === "") { btn.activated(); return }
            if (btn.armed) {
                btn.armed = false
                disarm.stop()
                btn.activated()
            } else {
                btn.armed = true
                disarm.restart()
            }
        }
    }
}