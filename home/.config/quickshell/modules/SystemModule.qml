import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: root

    property real shear: 7
    width: 22
    height: 130            //fits 4 icons, have to revisit once expanded panel is designed

    function tempIcon(celsius) {
        if (celsius < 50) return Icons.tempEmpty
        if (celsius < 65) return Icons.tempQuarter
        if (celsius < 80) return Icons.tempHalf
        if (celsius < 90) return Icons.tempThreeQ
        return Icons.tempFull
    }

    Shape {
        anchors.fill: parent
        antialiasing: true
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: Theme.wsInactiveBg
            strokeWidth: -1

            startX: 0; startY: 0
            PathLine { x: root.width; y: root.shear }
            PathLine { x: root.width; y: root.height }
            PathLine { x: 0;          y: root.height - root.shear }
        }
    }

    Column {
        anchors.fill: parent
        anchors.topMargin: root.shear + 6
        anchors.bottomMargin: root.shear + 6
        spacing: 10

        Repeater {
            model: 4

            Text {
                required property int index
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    switch (index) {
                        case 0: return Icons.cpu
                        case 1: return Icons.gpu
                        case 2: return Icons.memory
                        case 3: return root.tempIcon(SystemStats.tempCelsius)
                    }
                }
                color: Theme.wsNumberFg
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }
}