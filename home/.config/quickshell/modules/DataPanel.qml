import QtQuick

//--- DATA PANEL -------------------------------------------------------------
//A small framed panel with a title strip; children land in the body area
Rectangle {
    id: p

    property string title: ""
    property string tag: ""
    default property alias content: body.data

    color: Qt.rgba(Theme.field.r, Theme.field.g, Theme.field.b, 0.55)
    border.width: 1
    border.color: Theme.hairline

    Text {
        x: 10
        y: 8
        text: p.title
        color: Theme.textMuted
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 2
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 10
        y: 8
        text: p.tag
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }
    Rectangle {
        x: 10
        y: 24
        width: parent.width - 20
        height: 1
        color: Theme.hairline
    }
    Item {
        id: body
        x: 10
        y: 32
        width: parent.width - 20
        height: parent.height - 42
        clip: true
    }
}