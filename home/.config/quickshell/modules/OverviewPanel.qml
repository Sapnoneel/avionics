import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

//--- OVERVIEW PANEL ----------------------------------------------------------------------
//Full-screen transparent window, HUD body centered: one tile per workspace, windows as cards
//Click a tile = switch to it, click a card = focus that window, drag a card onto another tile = move the window there
PanelWindow {
    id: panel

    readonly property bool open: OverviewBridge.panelVisible
    readonly property color accent: Theme.hud
    readonly property int gap: 12
    readonly property int bodyH: 400

    //drag state (ghost position is in dragLayer coordinates)
    property var dragWin: null
    property real dragX: 0
    property real dragY: 0
    property int hoverWs: 0

    readonly property int activeWs: {
        var ws = Hyprland.workspaces.values
        for (var i = 0; i < ws.length; i++)
            if (ws[i].active) return ws[i].id
        return 0
    }

    //tiles: 1-4 always, every workspace that exists or has windows, plus one empty slot at the end to drop onto
    readonly property var wsIds: {
        var seen = {}
        var ids = []
        var add = function (n) { if (n > 0 && !seen[n]) { seen[n] = true; ids.push(n) } }
        for (var p = 1; p <= 4; p++) add(p)
        var ws = Hyprland.workspaces.values
        for (var i = 0; i < ws.length; i++) add(ws[i].id)
        var w = OverviewBridge.windows
        for (var j = 0; j < w.length; j++) add(w[j].ws)
        ids.sort(function (a, b) { return a - b })
        if (ids[ids.length - 1] < 10) ids.push(ids[ids.length - 1] + 1)
        return ids
    }
    readonly property int tileCount: wsIds.length
    readonly property int tileW: Math.max(120, Math.min(250, Math.floor((width - 200 - 28 - gap * (tileCount - 1)) / tileCount)))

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

    Shortcut { sequence: "Escape"; enabled: panel.open; onActivated: OverviewBridge.close() }

    //keep the list fresh while open (windows opening/closing elsewhere)
    Timer {
        interval: 1500
        repeat: true
        running: panel.open
        onTriggered: OverviewBridge.refresh()
    }

    //which tile is under the given dragLayer point (0 = none)
    function wsAt(x, y) {
        for (var i = 0; i < tilesRepeater.count; i++) {
            var t = tilesRepeater.itemAt(i)
            if (!t) continue
            var q = dragLayer.mapToItem(t, x, y)
            if (q.x >= 0 && q.x <= t.width && q.y >= 0 && q.y <= t.height) return t.wsId
        }
        return 0
    }

    function endDrag() {
        panel.dragWin = null
        panel.hoverWs = 0
        OverviewBridge.dragging = false
    }

    //click anywhere outside the panel body = dismisses
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: OverviewBridge.close()
        enabled: panel.open
    }

    Item {
        id: body
        anchors.centerIn: parent
        width: panel.tileCount * panel.tileW + panel.gap * (panel.tileCount - 1) + 28
        height: panel.bodyH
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

            //--- HEADER --------------------------------------------------------------------------
            Item {
                id: header
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 22

                Text {
                    id: title
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "WORKSPACES"
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.hudText
                }
                Text {
                    anchors.left: title.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: OverviewBridge.windows.length + " WINDOWS"
                    font.family: "monospace"
                    font.pixelSize: 10
                    color: panel.accent
                }
            }

            //--- FOOTER -------------------------------------------------------------------------
            Item {
                id: footer
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 14

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "click tile = switch · click window = focus · drag window onto a tile = move · esc close"
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hudSub
                }
            }

            //--- TILES ----------------------------------------------------------------------------
            Row {
                id: tilesRow
                anchors.top: header.bottom
                anchors.topMargin: 10
                anchors.bottom: footer.top
                anchors.bottomMargin: 8
                anchors.left: parent.left
                spacing: panel.gap

                Repeater {
                    id: tilesRepeater
                    model: panel.wsIds

                    Rectangle {
                        id: tile
                        required property var modelData
                        readonly property int wsId: modelData
                        readonly property bool isActive: wsId === panel.activeWs
                        readonly property bool isDrop: panel.dragWin !== null && panel.hoverWs === wsId && panel.dragWin.ws !== wsId
                        readonly property var wins: OverviewBridge.windows.filter(function (w) { return w.ws === tile.wsId })

                        width: panel.tileW
                        height: tilesRow.height
                        color: isDrop ? Theme.hudSel : Theme.hudDeep
                        border.color: isDrop ? Theme.hudHot : (isActive ? Theme.hudText : Theme.hudLine)
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }

                        //empty areas and the header: switch to this workspace
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: OverviewBridge.gotoWorkspace(tile.wsId)
                        }

                        Text {
                            id: hdr
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 8
                            text: "WS " + tile.wsId + (tile.isActive ? "  ●" : "")
                            font.family: "monospace"
                            font.pixelSize: 11
                            font.bold: true
                            color: tile.isActive ? Theme.hudText : Theme.hudSub
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            text: tile.wins.length > 0 ? tile.wins.length + " WIN" : ""
                            font.family: "monospace"
                            font.pixelSize: 9
                            color: panel.accent
                        }
                        Text {
                            visible: tile.wins.length === 0
                            anchors.centerIn: parent
                            text: tile.isDrop ? "DROP HERE" : "EMPTY"
                            font.family: "monospace"
                            font.pixelSize: 10
                            color: tile.isDrop ? Theme.hudText : Theme.hudMute
                        }

                        Flickable {
                            id: cards
                            anchors.top: hdr.bottom
                            anchors.topMargin: 8
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            clip: true
                            contentWidth: width
                            contentHeight: cardCol.height
                            boundsBehavior: Flickable.StopAtBounds

                            Column {
                                id: cardCol
                                width: cards.width
                                spacing: 6

                                Repeater {
                                    model: tile.wins

                                    Rectangle {
                                        id: card
                                        required property var modelData
                                        readonly property bool beingDragged: panel.dragWin !== null && panel.dragWin.address === modelData.address

                                        width: cardCol.width
                                        height: 42
                                        color: cardMa.containsMouse ? Theme.hudSel : Theme.hudBg
                                        border.color: Theme.hud
                                        border.width: 1
                                        opacity: beingDragged ? 0.3 : 1

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 2

                                            Text {
                                                width: parent.width
                                                text: card.modelData.class.toUpperCase()
                                                textFormat: Text.PlainText
                                                elide: Text.ElideRight
                                                font.family: "monospace"
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.hudText
                                            }
                                            Text {
                                                width: parent.width
                                                text: card.modelData.title
                                                textFormat: Text.PlainText
                                                elide: Text.ElideRight
                                                font.family: "monospace"
                                                font.pixelSize: 9
                                                color: Theme.hudBody
                                            }
                                        }

                                        //a short press = focus; moving more than a few px starts a drag
                                        MouseArea {
                                            id: cardMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor

                                            property real px0: 0
                                            property real py0: 0
                                            property bool moved: false

                                            onPressed: (mouse) => {
                                                var p = mapToItem(dragLayer, mouse.x, mouse.y)
                                                px0 = p.x
                                                py0 = p.y
                                                moved = false
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (!pressed) return
                                                var p = mapToItem(dragLayer, mouse.x, mouse.y)
                                                if (!moved && Math.abs(p.x - px0) + Math.abs(p.y - py0) > 8) {
                                                    moved = true
                                                    panel.dragWin = card.modelData
                                                    OverviewBridge.dragging = true
                                                }
                                                if (moved) {
                                                    panel.dragX = p.x
                                                    panel.dragY = p.y
                                                    panel.hoverWs = panel.wsAt(p.x, p.y)
                                                }
                                            }
                                            onReleased: {
                                                var wasMoved = moved
                                                var target = panel.hoverWs
                                                var w = card.modelData
                                                moved = false
                                                panel.endDrag()
                                                if (!wasMoved) OverviewBridge.focusWindow(w.address)
                                                else if (target > 0 && target !== w.ws) OverviewBridge.moveWindow(w.address, target)
                                            }
                                            onCanceled: {
                                                moved = false
                                                panel.endDrag()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    //--- DRAG GHOST (top layer, so it is not clipped by the tiles) --------------------------------------------------
    Item {
        id: dragLayer
        anchors.fill: parent
        z: 100

        Rectangle {
            visible: panel.dragWin !== null
            x: panel.dragX + 10
            y: panel.dragY + 10
            width: 190
            height: 40
            color: Theme.hudSel
            border.color: Theme.hudText
            border.width: 1
            opacity: 0.95

            Column {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2

                Text {
                    width: parent.width
                    text: panel.dragWin ? panel.dragWin.class.toUpperCase() : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: "monospace"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.hudText
                }
                Text {
                    width: parent.width
                    text: panel.dragWin ? panel.dragWin.title : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: "monospace"
                    font.pixelSize: 9
                    color: Theme.hudBody
                }
            }
        }
    }
}