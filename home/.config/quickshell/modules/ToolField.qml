import QtQuick

//--- TOOL FIELD -------------------------------------------------------
//Labelled text input with an optional trailing button
Item {
    id: fld

    property string label: ""
    property string hint: ""
    property string buttonText: ""
    property Item nextItem: null
    property Item prevItem: null
    property bool escapeAccepts: false
    property alias text: ti.text
    property alias textInput: ti

    signal accepted()
    signal buttonClicked()
    signal escaped()

    height: 50

    Text {
        text: fld.label
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 1
    }

    Rectangle {
        id: box
        y: 16
        width: parent.width - (fld.buttonText !== "" ? 72 : 0)
        height: 32
        color: Theme.field
        border.color: ti.activeFocus ? Theme.textMain : Theme.border
        border.width: 1

        TextInput {
            id: ti
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.textMain
            selectionColor: Theme.textMain
            selectedTextColor: Theme.barBg
            font.family: "monospace"
            font.pixelSize: 13
            clip: true
            selectByMouse: true
            KeyNavigation.tab: fld.nextItem
            KeyNavigation.backtab: fld.prevItem
            Keys.onReturnPressed: fld.accepted()
            Keys.onEnterPressed: fld.accepted()
            Keys.onEscapePressed: (event) => {
                if (fld.escapeAccepts) {
                    event.accepted = true;
                    fld.escaped();
                } else {
                    event.accepted = false;
                }
            }
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: ti.text === ""
            text: fld.hint
            color: Theme.faint
            font.family: "monospace"
            font.pixelSize: 13
        }
    }

    Rectangle {
        visible: fld.buttonText !== ""
        x: box.width + 8
        y: 16
        width: 64
        height: 32
        color: btnMouse.containsMouse ? "#ffffff" : Theme.textMain
        border.color: Theme.textMain
        border.width: 1

        Text {
            anchors.centerIn: parent
            text: fld.buttonText
            color: Theme.barBg
            font.family: "monospace"
            font.pixelSize: 11
            font.letterSpacing: 1
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fld.buttonClicked()
        }
    }
}