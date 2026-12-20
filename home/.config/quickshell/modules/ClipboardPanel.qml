import QtQuick
import Quickshell
import Quickshell.Wayland

//--- CLIPBOARD PANEL ---------------------------------------------------
//Transparent full-screen window; the HUD panel (`body`) moves INSIDE it, so dragging never reconfigures the window (no jitter)
//Clicking anywhere outside the panel dismisses it
//Position is remembered across restarts
PanelWindow {
    id: panel

    readonly property int panelW: 560
    readonly property int panelH: 420
    readonly property color accent: ClipboardBridge.privateMode ? Theme.hudHot : Theme.hud
    property alias query: searchInput.text

    //flat, filtered model: pins first, then history; ref = pin file name or numeric history id
    readonly property var items: {
        var q = searchInput.text.trim().toLowerCase()
        var out = []
        var pins = ClipboardBridge.pins
        var hist = ClipboardBridge.history
        for (var i = 0; i < pins.length; i++) {
            var p = pins[i]
            if (q === "" || p.preview.toLowerCase().indexOf(q) >= 0)
                out.push({ ref: p.name, type: p.type, preview: p.preview, thumb: p.thumb, pinned: true })
        }
        for (var j = 0; j < hist.length; j++) {
            var h = hist[j]
            if (q === "" || h.preview.toLowerCase().indexOf(q) >= 0)
                out.push({ ref: String(h.id), type: h.type, preview: h.preview, thumb: h.thumb, pinned: false })
        }
        return out
    }
    readonly property var selected: (list.currentIndex >= 0 && list.currentIndex < items.length) ? items[list.currentIndex] : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    readonly property bool open: ClipboardBridge.panelVisible

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close animation plays
    visible: open || body.opacity > 0.01

    //--- ACTIONS -----------------------------------------------------------
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function moveSel(d) {
        if (items.length === 0) return
        list.currentIndex = clamp(list.currentIndex + d, 0, items.length - 1)
    }

    //Enter = copy + auto-paste into the previously focused window; Ctrl+Enter = copy only
    function activate(copyOnly) {
        var c = selected
        if (!c) return
        if (copyOnly) {
            ClipboardBridge.copyEntry(c.ref)
            ClipboardBridge.close()
        } else {
            ClipboardBridge.pasteEntry(c.ref)
        }
    }

    function togglePin() {
        var c = selected
        if (!c) return
        if (c.pinned) ClipboardBridge.unpinEntry(c.ref)
        else ClipboardBridge.pinEntry(c.ref)
    }

    //Delete on a history row removes it; on a pinned row it upins
    function removeSelected() {
        var c = selected
        if (!c) return
        if (c.pinned) ClipboardBridge.unpinEntry(c.ref)
        else ClipboardBridge.deleteEntry(c.ref)
    }

    Shortcut {
        sequence: "Ctrl+P"
        enabled: panel.open
        onActivated: panel.togglePin()
    }
    Shortcut {
        sequence: "Ctrl+I"
        enabled: panel.open
        onActivated: ClipboardBridge.togglePrivate()
    }

    //--- POSITION -----------------------------------------------------------
    //body.x = pixels from the left edge, body.y = pixels from the top; saved as (x, pixels-from-bottom)
    function applySavedPos() {
        var sw = screen ? screen.width : 1920
        var sh = screen ? screen.height : 1080
        var x = ClipboardBridge.posX >= 0 ? ClipboardBridge.posX : Math.round((sw - panelW) / 2)
        var fromBottom = ClipboardBridge.posY >= 0 ? ClipboardBridge.posY : 40
        body.x = clamp(x, 0, sw - panelW)
        body.y = clamp(sh - panelH - fromBottom, 0, sh - panelH)
    }

    function commitPos() {
        var sh = screen ? screen.height : 1080
        ClipboardBridge.savePos(Math.round(body.x), Math.round(sh - panelH - body.y))
    }

    function initPanel() {
        applySavedPos()
        wipeChip.armed = false
        searchInput.text = ""
        list.currentIndex = 0
        searchInput.forceActiveFocus()
    }
    onVisibleChanged: if (visible && open) initPanel()
    onOpenChanged: if (open && visible) initPanel()

    //--- PANEL BODY -------------------------------------------------------------
    //click anywhere outside the panel body = dismisses
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: ClipboardBridge.close()
        enabled: panel.open
    }

    Item {
        id: body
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

            //--- HEADER (drag handle) -------------------------------------------
            Item {
                id: header
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 26

                MouseArea {
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: body
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0
                    drag.maximumX: panel.width - body.width
                    drag.minimumY: 0
                    drag.maximumY: panel.height - body.height
                    onReleased: panel.commitPos()
                }

                Text {
                    id: title
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CLIPBOARD"
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.hudText
                }
                Text {
                    anchors.left: title.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: ClipboardBridge.history.length + " ITEMS · " + ClipboardBridge.pins.length + " PINNED"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: panel.accent
                }

                //wipe chip: first click arms it, a second click within 3s clears the history (pins are kept)
                Rectangle {
                    id: wipeChip
                    property bool armed: false
                    anchors.right: privateChip.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: wipeText.implicitWidth + 16
                    height: 20
                    color: armed ? Theme.hudWarn : Theme.hudBg
                    border.color: armed ? Theme.hudHot : panel.accent
                    border.width: 1

                    Timer {
                        id: disarmTimer
                        interval: 3000
                        onTriggered: wipeChip.armed = false
                    }

                    Text {
                        id: wipeText
                        anchors.centerIn: parent
                        text: wipeChip.armed ? "CONFIRM WIPE?" : "WIPE"
                        font.family: "monospace"
                        font.pixelSize: 10
                        color: wipeChip.armed ? Theme.hudHot : Theme.hudText
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (wipeChip.armed) {
                                wipeChip.armed = false
                                disarmTimer.stop()
                                ClipboardBridge.wipeHistory()
                            } else {
                                wipeChip.armed = true
                                disarmTimer.restart()
                            }
                        }
                    }
                }

                //private-mode chip (click or Ctrl+I to toggle)
                Rectangle {
                    id: privateChip
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: chipText.implicitWidth + 16
                    height: 20
                    color: Theme.hudBg
                    border.color: panel.accent
                    border.width: 1

                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: ClipboardBridge.privateMode ? "◌ PRIVATE" + Math.max(1, Math.ceil(ClipboardBridge.privateLeft / 60)) + "m" : "● REC"
                        font.family: "monospace"
                        font.pixelSize: 10
                        color: ClipboardBridge.privateMode ? Theme.hudHot : Theme.hudText
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: ClipboardBridge.togglePrivate()
                    }
                }
            }

            //--- SEARCH BOX ---------------------------------------------------------------------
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

                    onTextChanged: list.currentIndex = 0

                    Keys.onEscapePressed: ClipboardBridge.close()
                    Keys.onUpPressed: panel.moveSel(-1)
                    Keys.onDownPressed: panel.moveSel(1)
                    Keys.onReturnPressed: (event) => panel.activate((event.modifiers & Qt.ControlModifier) !== 0)
                    Keys.onEnterPressed: (event) => panel.activate((event.modifiers & Qt.ControlModifier) !== 0)
                    //Delete removes the selected entry only while the search box is empty; otherwise it edits text
                    Keys.onDeletePressed: (event) => {
                        if (text.length === 0) {
                            panel.removeSelected()
                            event.accepted = true
                        } else {
                            event.accepted = false
                        }
                    }

                    Text {
                        visible: searchInput.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "type to filter..."
                        font.family: "monospace"
                        font.pixelSize: 12
                        color: Theme.hudMute
                    }
                }
            }

            //--- FOOTER (key hints + position) -----------------------------------------------
            Item {
                id: footer
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 14

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↑↓ select · ↵ paste · ^↵ copy · ^P pin · del remove · ^I private · esc"
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hudSub
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (list.count === 0 ? 0 : list.currentIndex + 1) + "/" + list.count
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: panel.accent
                }
            }

            //--- ENTRY LIST --------------------------------------------------------
            ListView {
                id: list
                anchors.top: searchBox.bottom
                anchors.topMargin: 10
                anchors.bottom: footer.top
                anchors.bottomMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                clip: true
                spacing: 4
                model: panel.items
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false

                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                onCountChanged: if (currentIndex >= count) currentIndex = Math.max(0, count - 1)

                delegate: Item {
                    id: row
                    width: list.width
                    height: 50

                    readonly property bool sel: ListView.isCurrentItem
                    readonly property bool isImg: modelData.type === "image"
                    readonly property bool hot: sel || rowArea.containsMouse

                    Rectangle {
                        anchors.fill: parent
                        color: row.sel ? Theme.hudSel : Theme.hudBg
                        border.color: row.sel ? Theme.hudText : Theme.hudLine
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durFast } }
                    }

                    //pinned marker bar
                    Rectangle {
                        visible: modelData.pinned
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        color: Theme.hudText
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPositionChanged: list.currentIndex = index
                        onClicked: (mouse) => {
                            list.currentIndex = index
                            panel.activate(mouse.button === Qt.RightButton)
                        }
                    }

                    //thumbnail / type tag
                    Rectangle {
                        id: thumbBox
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 38
                        color: Theme.hudDeep
                        border.color: panel.accent
                        border.width: 1
                        
                        Image {
                            visible: row.isImg && modelData.thumb !== ""
                            anchors.fill: parent
                            anchors.margins: 2
                            source: (row.isImg && modelData.thumb !== "") ? "file://" + modelData.thumb : ""
                            sourceSize: Qt.size(76, 76)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            visible: !row.isImg
                            anchors.centerIn: parent
                            text: "TXT"
                            font.family: "monospace"
                            font.pixelSize: 9
                            color: panel.accent
                        }
                    }

                    //preview text
                    Text {
                        anchors.left: thumbBox.right
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 64
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.isImg ? modelData.preview.replace(/^\[\[ (binary data|pinned image) ?/, "IMG  ·   ").replace(/ ?\]\]$/, "") : modelData.preview
                        font.family: "monospace"
                        font.pixelSize: 11
                        color: row.sel ? Theme.hudText : Theme.hudBody
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    //pinned glyph when idle
                    Text {
                        visible: modelData.pinned && !row.hot
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "◆"
                        font.pixelSize: 11
                        color: Theme.hudText
                    }

                    //hover / selected action button: pin + delete
                    Row {
                        visible: row.hot
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Rectangle {
                            width: 24
                            height: 24
                            color: Theme.hudBg
                            border.color: Theme.hud
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: modelData.pinned ? "◆" : "◇"
                                font.pixelSize: 11
                                color: Theme.hudText
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    list.currentIndex = index
                                    panel.togglePin()
                                }
                            }
                        }
                        Rectangle {
                            width: 24
                            height: 24
                            color: Theme.hudBg
                            border.color: Theme.hud
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 11
                                color: Theme.hudText
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    list.currentIndex = index
                                    panel.removeSelected()
                                }
                            }
                        }
                    }
                }
            }

            //--- EMPTY STATE -----------------------------------------------------------
            Text {
                visible: list.count === 0
                anchors.centerIn: list
                text: (ClipboardBridge.history.length + ClipboardBridge.pins.length) === 0 ? "CLIPBOARD EMPTY" : "NO MATCH"
                font.family: "monospace"
                font.pixelSize: 11
                color: Theme.hudMute
            }
        }
    }
}