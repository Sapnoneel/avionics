import QtQuick
import Quickshell
import Quickshell.Wayland

//--- CHEATSHEET PANEL ---------------------------------------------------------------
//Same structure as ClipboardPanel: transparent full-screen window, HUD body centered inside it, click outside dismisses
//Read-only: no drag, no saved position; Two balanced columns of groups; search filters keys, labels and group names
PanelWindow {
    id: panel

    readonly property int panelW: 860
    readonly property int panelH: Math.min(760, height - 60)
    readonly property color accent: Theme.hud
    readonly property bool open: CheatsheetBridge.panelVisible

    //filtered groups split into 2 columns, keeping group order (1st half left, 2nd half right)
    readonly property var cols: {
        var q = searchInput.text.trim().toLowerCase()
        var src = CheatsheetBridge.groups
        var out = []
        var count = 0
        for (var i = 0; i < src.length; i++) {
            var g = src[i]
            var groupHit = q !== "" && g.name.toLowerCase().indexOf(q) >= 0
            var items = []
            for (var j = 0; j < g.items.length; j++) {
                var it = g.items[j]
                if (q === "" || groupHit || it.label.toLowerCase().indexOf(q) >= 0 || it.keys.join(" ").toLowerCase().indexOf(q) >= 0)
                    items.push(it)
            }
            if (items.length > 0) {
                out.push({ name: g.name, items: items })
                count += items.length
            }
        }
        var heights = []
        var sum = 0
        for (var k = 0; k < out.length; k++) {
            heights.push(22 + 21 * out[k].items.length + 8)
            sum += heights[k]
        }
        //contiguous split that minimises the taller column
        var best = 0
        var bestMax = sum + 1
        var run = 0
        for (var s = 0; s <= out.length; s++) {
            var mx = Math.max(run, sum - run)
            if (mx <= bestMax) { bestMax = mx; best = s }
            if (s < out.length) run += heights[s]
        }
        return { left: out.slice(0, best), right: out.slice(best), count: count }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close animation plays
    visible: open || body.opacity > 0.01

    function scrollBy(d) {
        var maxY = Math.max(0, flick.contentHeight - flick.height)
        flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + d))
    }

    function initPanel() {
        searchInput.text = ""
        flick.contentY = 0
        searchInput.forceActiveFocus()
    }
    onVisibleChanged: if (visible && open) initPanel()
    onOpenChanged: if (open && visible) initPanel()

    //one column of groups (header + rows of keycaps and a label)
    component GroupList: Column {
        id: gl
        property var groups: []
        spacing: 8

        Repeater {
            model: gl.groups

            Column {
                id: grp
                required property var modelData
                width: gl.width
                spacing: 1

                Item {
                    width: grp.width
                    height: 22

                    Text {
                        id: gname
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "▌ " + grp.modelData.name
                        font.family: "monospace"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.hudText
                    }
                    Rectangle {
                        anchors.left: gname.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 1
                        color: Theme.hudLine
                    }
                }

                Repeater {
                    model: grp.modelData.items

                    Item {
                        id: row
                        required property var modelData
                        width: grp.width
                        height: 20

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Repeater {
                                model: row.modelData.keys

                                Rectangle {
                                    id: cap
                                    required property var modelData
                                    width: capText.implicitWidth + 10
                                    height: 16
                                    color: Theme.hudDeep
                                    border.color: Theme.hud
                                    border.width: 1

                                    Text {
                                        id: capText
                                        anchors.centerIn: parent
                                        text: cap.modelData
                                        font.family: "monospace"
                                        font.pixelSize: 9
                                        color: Theme.hudText
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 146
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.label
                            elide: Text.ElideRight
                            font.family: "monospace"
                            font.pixelSize: 11
                            color: row.modelData.auto ? Theme.hudMute : Theme.hudBody
                        }
                    }
                }
            }
        }
    }

    //click anywhere outside the panel body = dismisses
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: CheatsheetBridge.close()
        enabled: panel.open
    }

    Item {
        id: body
        anchors.centerIn: parent
        width: panel.panelW
        height: panel.panelH
        opacity: panel.open ? 1 : 0
        scale: panel.open ? 1 : Theme.popScale
        transformOrigin: Item.Center
        transform: Translate {
            y: panel.open ? 0 : 12
            Behavior on y {
                NumberAnimation {
                    duration: panel.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
                }
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: panel.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: panel.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: panel.open ? Theme.curveOut : Theme.curveIn
            }
        }

        ClipboardFrame {
            anchors.fill: parent
            accentColor: panel.accent
        }

        //swallow clicks on empty panel areas so they don't reach the backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Item {
            anchors.fill: parent
            anchors.margins: 14

            //--- HEADER -------------------------------------------------------------------
            Item {
                id: header
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 26

                Text {
                    id: title
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "KEYBINDS"
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.hudText
                }
                Text {
                    anchors.left: title.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.cols.count + " SHOWN"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: panel.accent
                }
            }

            //--- SEARCH BOX -----------------------------------------------------------------
            Rectangle {
                id: searchBox
                anchors.top: header.bottom
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right
                height: 30
                color: Theme.hudBg
                border.color: searchInput.activeFocus ? Theme.hudText : panel.accent
                border.width: 1

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "›"
                    font.family: "monospace"
                    font.pixelSize: 14
                    color: panel.accent
                }

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 26
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "monospace"
                    font.pixelSize: 12
                    color: Theme.hudText
                    selectionColor: Theme.hud
                    clip: true

                    onTextChanged: flick.contentY = 0

                    Keys.onEscapePressed: CheatsheetBridge.close()
                    Keys.onUpPressed: panel.scrollBy(-66)
                    Keys.onDownPressed: panel.scrollBy(66)
                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_PageUp) { panel.scrollBy(-flick.height); event.accepted = true }
                        else if (event.key === Qt.Key_PageDown) { panel.scrollBy(flick.height); event.accepted = true }
                    }

                    Text {
                        visible: searchInput.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "type a key, action or group..."
                        font.family: "monospace"
                        font.pixelSize: 12
                        color: Theme.hudMute
                    }
                }
            }

            //--- FOOTER --------------------------------------------------------------
            Item {
                id: footer
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 14

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "type to filter · ↑↓ scroll · esc close · dim rows = unlabeled"
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hudSub
                }
            }

            //--- GROUPS ------------------------------------------------------------------
            Flickable {
                id: flick
                anchors.top: searchBox.bottom
                anchors.topMargin: 12
                anchors.bottom: footer.top
                anchors.bottomMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                clip: true
                contentWidth: width
                contentHeight: colsRow.height
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: colsRow
                    spacing: 28

                    GroupList {
                        width: (flick.width - 28) / 2
                        groups: panel.cols.left
                    }
                    GroupList {
                        width: (flick.width - 28) / 2
                        groups: panel.cols.right
                    }
                }
            }

            //--- EMPTY / ERROR STATE -----------------------------------------------------
            Text {
                visible: panel.cols.count === 0
                anchors.centerIn: flick
                text: CheatsheetBridge.error !== "" ? CheatsheetBridge.error.toUpperCase() : "NO MATCH"
                font.family: "monospace"
                font.pixelSize: 11
                color: Theme.hudMute
            }
        }
    }
}