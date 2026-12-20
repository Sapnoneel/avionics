import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

//--- CAVA VISUALIZER ------------------------------------------
//Same slash-shape geometry as WorkspaceButton, containing bars that grow from ONE fixed edge only (left) - no centered/mirrored growth
Item {
    id: root

    property real shear: 7
    width: 22
    height: 70

    property var levels: []       //array of 0-8 ints, one per cava bar
    property bool restarting: false
    Timer { id: restartTimer; interval: 350; onTriggered: root.restarting = false }
    Connections {
        target: AudioSinks
        function onSwitched() { root.restarting = true; restartTimer.restart() }
    }

    Process {
        command: [Quickshell.env("HOME") + "/.config/quickshell/scripts/cava-raw.sh"]
        running: AudioActivity.visualizing && !root.restarting
        onRunningChanged: if (!running) root.levels = []

        stdout: SplitParser {
            onRead: data => {
                let arr = [];
                for (let i = 0; i < data.length; i++) {
                    arr.push(parseInt(data[i]) || 0);
                }
                root.levels = arr;
            }
        }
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
        anchors.topMargin: root.shear + 9
        anchors.bottomMargin: root.shear + 4
        anchors.leftMargin: 2
        anchors.rightMargin: 3
        spacing: 2

        Repeater {
            model: root.levels

            Rectangle {
                required property int modelData
                //Grows from the LEFT edge only - width scales with level, x stays fixed at 0, never centered
                x: 0
                width: (modelData / 8) * (root.width - 6)
                height: 4
                color: Theme.wsNumberFg

                Behavior on width {
                    NumberAnimation { duration: 80 }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: MediaBridge.toggleAt(root.mapToItem(null, 0, root.height / 2).y)
    }
}