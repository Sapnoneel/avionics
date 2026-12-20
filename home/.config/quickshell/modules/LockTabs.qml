import QtQuick

//--- LOCK / POWER TABS ----------------------------------------------------
//State lives in LockSettingsBridge.tab
Item {
    id: tabs
    height: 24

    readonly property var items: [
        { key: "lock", label: "LOCK" },
        { key: "power", label: "POWER" }
    ]

    Row {
        spacing: 26
        Repeater {
            model: tabs.items
            delegate: Item {
                id: t
                required property var modelData
                readonly property bool active: LockSettingsBridge.tab === modelData.key
                width: lbl.implicitWidth
                height: tabs.height

                Text {
                    id: lbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: t.modelData.label
                    color: (t.active || tabMouse.containsMouse) ? Theme.textMain : Theme.textMuted
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    font.letterSpacing: 2
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: t.active ? Theme.hudHot : "transparent"
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: LockSettingsBridge.tab = t.modelData.key
                }
            }
        }
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: "TAB"
        color: Theme.faint
        font.family: "monospace"
        font.pixelSize: 9
        font.letterSpacing: 1
    }
}