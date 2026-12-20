import QtQuick

Item {
    width: 25
    height: 25

    Text {
        anchors.centerIn: parent
        text: "⏻"
        color: Theme.barBotFg
        font.pixelSize: 14
    }

    MouseArea {
        anchors.fill: parent
        onClicked: PowerControlsBridge.toggle()
    }
}