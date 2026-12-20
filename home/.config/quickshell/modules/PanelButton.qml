import QtQuick

//Flat HUD button (same look as the clock settings buttons)
Rectangle {
    id: b
    property string label: ""
    property bool danger: false
    signal clicked()

    height: 34
    color: bm.containsMouse ? Theme.surface : "transparent"
    border.color: b.danger ? Theme.dangerDim : Theme.border
    border.width: 1

    Text {
        anchors.centerIn: parent
        text: b.label
        color: b.danger ? Theme.danger : Theme.textMain
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: 2
    }
    MouseArea {
        id: bm
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}