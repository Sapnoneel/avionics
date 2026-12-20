import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: ed

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: ScreenshotBridge.phase === "ready"

    property color lineColor: "#cfd4d8"
    property string tool: "highlight"           //highlight | pen | shape | text
    property string clockText: ""

    //--- Annotation State (Coordinates are in Image Pixels) -------------------------------------
    property var items: []
    property var redoItems: []
    property var currentItem: null

    //--- Picker State -----------------------------------------------------
    property var palette: ["#ff3b30", "#ffd60a", "#34c759", "#29b6f6", "#ffffff", "#1c1c1e"]
    property string penColor: "#ff3b30"       //"ink" color: pen, and later shapes/text
    property string hlColor: "#ffd60a"        //highlight has its own
    property int sizeIdx: 1                     //0 = S, 1 = M, 2 = L
    property var penWidths: [2, 4, 8]
    property var hlWidths: [14, 24, 40]
    property string shapeKind: "rect"           //rect | ellipse | line | arrow

    //--- Text Tool --------------------------------------------------------------
    property var textSizes: [18, 28, 44]        //image pixels, S / M / L
    property real textSize: textSizes[sizeIdx]
    property bool textEditing: false
    property real textX: 0                      //image pixels
    property real textY: 0

    function beginText(px, py) {
        if (textEditing) finishText(true)       //click elsewhere commits the previous box
        textX = px
        textY = py
        textBox.text = ""
        textEditing = true
        textBox.forceActiveFocus()
    }
    function finishText(commit) {
        if (!textEditing) return
        var t = textBox.text
        textEditing = false
        if (commit && t.trim().length > 0) {
            items = items.concat([{
                type: "text", x: textX, y: textY,
                text: t, color: activeColor, size: textSize
            }])
            redoItems = []
        }
        content.forceActiveFocus()                 //hand keyboard focus back for Esc / shortcuts
    }

    //--- Export --------------------------------------------------
    property string exportScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/screenshot-export.sh"
    property string pendingExport: ""

    function requestExport(mode) {
        if (contentW <= 0 || contentH <= 0 || pendingExport !== "") return
        finishText(true)                           //commit any text still being typed
        pendingExport = mode
        exportTimer.restart()                      //let the hidden full-res canvas repaint first
    }
    function exportFailed() {
        pendingExport = ""
        Quickshell.execDetached(["notify-send", "-a", "Screenshot", "-u", "critical", "Export failed", "Could not render the image"])
    }

    Timer {
        id: exportTimer
        interval: 150
        onTriggered: {
            var mode = ed.pendingExport
            var path = "/tmp/rice-shot/export-" + Date.now() + ".png"
            var queued = exportStage.grabToImage(function(result) {
                if (result.saveToFile(path)) {
                    ed.pendingExport = ""
                    Quickshell.execDetached([ed.exportScript, mode, path])
                    ScreenshotBridge.cancel()           //closes the editor
                } else {
                    ed.exportFailed()                   //editor stays open, nothing lost
                }
            })
            if (!queued) ed.exportFailed()
        }
    }

    onToolChanged: finishText(true)

    property string activeColor: tool === "highlight" ? hlColor : penColor
    property real activeWidth: (tool === "highlight" ? hlWidths : penWidths)[sizeIdx]

    function setActiveColor(c) {
        if (tool === "highlight") hlColor = c
        else penColor = c
    }

    //Shift-constrain: square/circle for rect+ellipse, 45-degree snap for line+arrow
    function constrained(kind, x1, y1, x2, y2, shift) {
        if (!shift) return { x: x2, y: y2 }
        var dx = x2 - x1, dy = y2 - y1
        var nx, ny
        if (kind === "rect" || kind === "ellipse") {
            var s = Math.max(Math.abs(dx), Math.abs(dy))
            nx = x1 + (dx < 0 ? -s : s)
            ny = y1 + (dy < 0 ? -s : s)
        } else {
            var len = Math.sqrt(dx * dx + dy * dy)
            var step = Math.PI / 4
            var ang = Math.round(Math.atan2(dy, dx) / step) * step
            nx = x1 + len * Math.cos(ang)
            ny = y1 + len * Math.sin(ang)
        }
        return { x: Math.max(0, Math.min(contentW, nx)), y: Math.max(0, Math.min(contentH, ny)) }
    }

    function resetAnnotations() {
        items = []
        redoItems = []
        currentItem = null
        textEditing = false
        pendingExport = ""
    }
    function commitCurrent() {
        if (!currentItem) return
        items = items.concat([currentItem])
        redoItems = []
        currentItem = null
    }
    function undo() {
        if (items.length === 0) return
        var last = items[items.length - 1]
        items = items.slice(0, items.length - 1)
        redoItems = redoItems.concat([last])
    }
    function redo() {
        if (redoItems.length === 0) return
        var it = redoItems[redoItems.length - 1]
        redoItems = redoItems.slice(0, redoItems.length - 1)
        items = items.concat([it])
    }
    //stage-local mouse coordinate -> image pixel, clamped to the stage
    function toImg(v, max) { return Math.max(0, Math.min(max, v)) / fitScale }

    onVisibleChanged: resetAnnotations()

    //content size in image pixels (region = crop rect, otherwise the whole frame)
    property bool hasCrop: ScreenshotBridge.cropW > 0 && ScreenshotBridge.cropH > 0
    property real contentW: hasCrop ? ScreenshotBridge.cropW : img.implicitWidth
    property real contentH: hasCrop ? ScreenshotBridge.cropH : img.implicitHeight

    //stage area (everything right of the tool rail, inside the HUD margins)
    property real areaX: 136
    property real areaY: 80
    property real areaW: width - 136 - 64
    property real areaH: height - 160
    property real fitScale: (contentW > 0 && contentH > 0) ? Math.min(1, (areaW - 32) / contentW, (areaH - 32) / contentH) : 1

    Timer {
        interval: 1000
        running: ed.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: ed.clockText = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm:ss")
    }

    Item {
        id: content
        anchors.fill: parent
        focus: ed.visible

        Keys.onEscapePressed: ScreenshotBridge.cancel()
        
        //Keyboard Shortcuts (window-level, independent of which item holds focus)
        Shortcut { sequence: "1"; enabled: ed.visible; onActivated: ed.tool = "highlight" }
        Shortcut { sequence: "2"; enabled: ed.visible; onActivated: ed.tool = "pen" }
        Shortcut { sequence: "3"; enabled: ed.visible; onActivated: ed.tool = "shape" }
        Shortcut { sequence: "4"; enabled: ed.visible; onActivated: ed.tool = "text" }
        Shortcut { sequence: "Ctrl+Z"; enabled: ed.visible; onActivated: ed.undo() }
        Shortcut { sequence: "Ctrl+Shift+Z"; enabled: ed.visible; onActivated: ed.redo() }
        Shortcut { sequence: "Ctrl+Y"; enabled: ed.visible; onActivated: ed.redo() }
        Shortcut { sequence: "Ctrl+S"; enabled: ed.visible; onActivated: ed.requestExport("save") }
        Shortcut { sequence: "Ctrl+C"; enabled: ed.visible && !ed.textEditing; onActivated: ed.requestExport("copy") }

        Rectangle { anchors.fill: parent; color: "#ee050607" }
        RecordingHUDBackdrop { anchors.fill: parent }

        //image stage
        Item {
            id: stage
            clip: true
            width: ed.contentW * ed.fitScale
            height: ed.contentH * ed.fitScale
            x: ed.areaX + (ed.areaW - width) / 2
            y: ed.areaY + (ed.areaH - height) / 2

            Image {
                id: img
                anchors.fill: parent
                source:ScreenshotBridge.shotPath !== "" ? "file://" + ScreenshotBridge.shotPath : ""
                sourceClipRect : ed.hasCrop ? Qt.rect(ScreenshotBridge.cropX, ScreenshotBridge.cropY, ScreenshotBridge.cropW, ScreenshotBridge.cropH) : Qt.rect(0, 0, 0, 0)
                cache: false
                asynchronous: false
                fillMode: Image.Stretch
                smooth: true
            }

            AnnotationCanvas {
                id: annotations
                anchors.fill: parent
                fitScale: ed.fitScale
                items: ed.items
                current: ed.currentItem
            }

            MouseArea {
                id: drawArea
                anchors.fill: parent
                cursorShape: ed.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor

                onPressed: (mouse) => {
                    var px = ed.toImg(mouse.x, drawArea.width)
                    var py = ed.toImg(mouse.y, drawArea.height)
                    if (ed.tool === "text") {
                        ed.beginText(px, py)
                        return
                    }
                    if (ed.tool === "shape") {
                        ed.currentItem = {
                            type: "shape",
                            kind: ed.shapeKind,
                            color: ed.activeColor,
                            width: ed.activeWidth,
                            x1: px, y1: py, x2: px, y2: py
                        }
                    } else {
                        var hl = ed.tool === "highlight"
                        ed.currentItem = {
                            type: "stroke",
                            color: ed.activeColor,
                            width: ed.activeWidth,
                            alpha: hl ? 0.4 : 1.0,
                            cap: hl ? "butt" : "round",
                            points: [ { x: px, y: py } ]
                        }
                    }
                }
                onPositionChanged: (mouse) => {
                    if (!ed.currentItem) return
                    var px = ed.toImg(mouse.x, drawArea.width)
                    var py = ed.toImg(mouse.y, drawArea.height)
                    if (ed.currentItem.type === "shape") {
                        var c = ed.constrained(ed.currentItem.kind, ed.currentItem.x1, ed.currentItem.y1, px, py, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                        ed.currentItem.x2 = c.x
                        ed.currentItem.y2 = c.y
                    } else {
                        ed.currentItem.points.push({ x: px, y: py })
                    }
                    annotations.requestPaint()
                }
                onReleased: {
                    var it = ed.currentItem
                    if (it && it.type === "shape" && Math.abs(it.x2 - it.x1) < 3 && Math.abs(it.y2 - it.y1) < 3) {
                        ed.currentItem = null              //accidental click, no shape
                        return
                    }
                    ed.commitCurrent()
                }
            }

            //Text Entry Box
            Rectangle {
                visible: ed.textEditing
                x: textBox.x - 6
                y: textBox.y - 4
                width: Math.max(textBox.contentWidth, 24) + 12
                height: textBox.contentHeight + 8
                color: "#40000000"
                border.color: ed.lineColor
                border.width: 1
            }
            TextEdit {
                id: textBox
                visible: ed.textEditing
                x: ed.textX * ed.fitScale
                y: ed.textY * ed.fitScale
                color: ed.activeColor
                font.pixelSize: Math.max(8, ed.textSize * ed.fitScale)
                font.bold: true
                font.family: "sans-serif"
                wrapMode: TextEdit.NoWrap
                selectByMouse: true

                Keys.onEscapePressed: ed.finishText(false)
                Keys.onReturnPressed: (event) => {
                    if (event.modifiers & Qt.ShiftModifier) event.accepted = false
                    else ed.finishText(true)
                }
                Keys.onEnterPressed: (event) => {
                    if (event.modifiers & Qt.ShiftModifier) event.accepted = false
                    else ed.finishText(true)
                }
            }
        }

        CornerBrackets {
            anchors.fill: stage
            anchors.margins: -14
            bracketColor: ed.lineColor
        }

        //hidden full-resolution copy of the image + annotations, used only for export
        Item {
            id: exportStage
            x: -(ed.contentW + 200)
            y: 0
            width: ed.contentW
            height: ed.contentH

            Image {
                anchors.fill: parent
                source: ScreenshotBridge.shotPath !== "" ? "file://" +ScreenshotBridge.shotPath : ""
                sourceClipRect: ed.hasCrop ? Qt.rect(ScreenshotBridge.cropX, ScreenshotBridge.cropY, ScreenshotBridge.cropW, ScreenshotBridge.cropH) : Qt.rect(0, 0, 0, 0)
                cache: false
                asynchronous: false
                fillMode: Image.Stretch
            }
            AnnotationCanvas {
                anchors.fill: parent
                fitScale: 1
                items: ed.items
                current: null
            }
        }

        //tool rail
        Rectangle {
            id: rail
            x: 24
            width: 72
            height: toolCol.height + 32
            anchors.verticalCenter: parent.verticalCenter
            color: "#0dffffff"
            border.color: ed.lineColor
            border.width: 1

            Column {
                id: toolCol
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 16
                spacing: 10

                //--- Tools ----------------------------------------------------
                Repeater {
                    model: [
                        { id: "highlight", label: "HLT" },
                        { id: "pen",       label: "PEN" },
                        { id: "shape",     label: "SHP" },
                        { id: "text",      label: "TXT" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: 52
                        height: 44
                        color: ed.tool === modelData.id ? "#33cfd4d8" : (toolMouse.containsMouse ? "#14cfd4d8" : "transparent")
                        border.color: ed.tool === modelData.id ? ed.lineColor : "#55cfd4d8"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: ed.tool === modelData.id ? "white" : "#8a9096"
                            font.pixelSize: 12
                            font.family: "monospace"
                        }
                        MouseArea {
                            id: toolMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: ed.tool = modelData.id
                        }
                    }
                }

                Rectangle { width: 52; height: 1; color: "#55cfd4d8" }

                Repeater {
                    model: [ { id: "copy", label: "COPY" }, { id: "save", label: "SAVE" } ]
                    delegate: Rectangle {
                        required property var modelData
                        width: 52
                        height: 30
                        color: actionMouse.containsMouse ? "#33cfd4d8" : "transparent"
                        border.color: ed.lineColor
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "white"
                            font.pixelSize: 12
                            font.family: "monospace"
                        }
                        MouseArea {
                            id: actionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: ed.requestExport(modelData.id)
                        }
                    }
                }

                Rectangle { width: 52; height: 1; color: "#55cfd4d8" }

                //--- Colors (2x3) --------------------------------------------
                Item {
                    width: 52
                    height: swatchGrid.height

                    Grid {
                        id: swatchGrid
                        anchors.horizontalCenter: parent.horizontalCenter
                        columns: 2
                        spacing: 6

                        Repeater {
                            model: ed.palette
                            delegate: Rectangle {
                                required property string modelData
                                width: 22
                                height: 22
                                color: modelData
                                border.width: ed.activeColor === modelData ? 2 : 1
                                border.color: ed.activeColor === modelData ? "white" : "#55cfd4d8"

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: ed.setActiveColor(modelData)
                                }
                            }
                        }
                    }
                }

                Rectangle { width: 52; height: 1; color: "#55cfd4d8" }

                //--- Thickness (S / M / L) -------------------------------------------------
                Repeater {
                    model: [0, 1, 2]
                    delegate: Rectangle {
                        required property int modelData
                        width: 52
                        height: 26
                        color: ed.sizeIdx === modelData ? "#33cfd4d8" : "transparent"
                        border.color: ed.sizeIdx === modelData ? ed.lineColor : "#55cfd4d8"
                        border.width: 1

                        Rectangle {
                            anchors.centerIn: parent
                            width: 6 + modelData * 4
                            height: width
                            radius: width / 2
                            color: ed.activeColor
                            border.width: 1
                            border.color: "#55cfd4d8"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: ed.sizeIdx = modelData
                        }
                    }
                }
            }
        }

        //Shape sub-options (only while the SHP tool is active)
        Rectangle {
            visible: ed.tool === "shape"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44
            width: shapeRow.width + 20
            height: 34
            color: "#0dffffff"
            border.color: ed.lineColor
            border.width: 1

            Row {
                id: shapeRow
                anchors.centerIn: parent
                spacing: 8

                Repeater {
                    model: [
                        { id: "rect",    label: "RECT" },
                        { id: "ellipse", label: "OVAL" },
                        { id: "line",    label: "LINE" },
                        { id: "arrow",   label: "ARRW" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: 52
                        height: 22
                        color: ed.shapeKind === modelData.id ? "#33cfd4d8" : "transparent"
                        border.color: ed.shapeKind === modelData.id ? ed.lineColor : "#55cfd4d8"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: ed.shapeKind === modelData.id ? "white" : "#8a9096"
                            font.pixelSize: 12
                            font.family: "monospace"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: ed.shapeKind = modelData.id
                        }
                    }
                }
            }
        }

        //HUD telemetry
        Text {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 24
            text: "EDIT-CTL // " + ScreenshotBridge.mode.toUpperCase() + " // " + ed.tool.toUpperCase()
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 24
            text: ed.clockText
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 24
            text: "SAVE // " + ScreenshotBridge.saveDirLabel
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 24
            text: ed.tool === "text" ? "CLICK PLACE  ·  ENTER COMMIT  ·  SHIFT+ENTER NEWLINE  ·  ESC CANCEL" : (ed.tool === "shape" ? "SHIFT CONSTRAIN  ·  CTRL+Z UNDO  ·  CTRL+S SAVE  ·  CTRL+C COPY  ·  ESC DISCARD" : "1-4 TOOLS  ·  CTRL+Z UNDO  ·  CTRL+S SAVE  ·  CTRL+C COPY  ·  ESC DISCARD")
            color: "#8a9096"
            font.pixelSize: 12
            font.family: "monospace"
        }
    }
}