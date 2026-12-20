import QtQuick

//Compact "label ....... [ - value + ]" row
Item {
    id: r
    property string label: ""
    property string valueText: ""
    signal minus()
    signal plus()
    height: 34

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: r.label
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: 1
    }

    Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 190
        height: 30
        color: Theme.field
        border.color: Theme.border
        border.width: 1

        Rectangle {
            width: 30
            height: parent.height
            color: minusMouse.containsMouse ? Theme.surface : "transparent"
            Text {
                anchors.centerIn: parent
                text: "-"
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
            }
            MouseArea {
                id: minusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: r.minus()
            }
        }
        Text {
            anchors.centerIn: parent
            text: r.valueText
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 13
        }
        Rectangle {
            anchors.right: parent.right
            width: 30
            height: parent.height
            color: plusMouse.containsMouse ? Theme.surface : "transparent"
            Text {
                anchors.centerIn: parent
                text: "+"
                color: Theme.textMain
                font.family: "monospace"
                font.pixelSize: 15
            }
            MouseArea {
                id: plusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: r.plus()
            }
        }
    }
}