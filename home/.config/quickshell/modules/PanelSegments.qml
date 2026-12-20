import QtQuick

//Label + segmented choice (one active option, same colours as the clock settings ON/OFF toggle)
Item {
    id: seg
    property string label: ""
    property var options: []        //[{ key: "dissolve", text: "DISSOLVE" }, ...]
    property string current: ""
    signal picked(string key)
    height: 50

    Text {
        text: seg.label
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    Row {
        y: 16
        width: parent.width
        spacing: 6

        Repeater {
            model: seg.options
            delegate: Rectangle {
                id: opt
                required property var modelData
                readonly property bool on: seg.current === modelData.key
                width: (seg.width - (seg.options.length - 1) * 6) / seg.options.length
                height: 32
                color: on ? Theme.textMain : (om.containsMouse ? Theme.surface : "transparent")
                border.color: on ? Theme.textMain: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: opt.modelData.text
                    color: opt.on ? Theme.barBg : Theme.textMain
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.letterSpacing: 2
                }
                MouseArea {
                    id: om
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: seg.picked(opt.modelData.key)
                }
            }
        }
    }
}