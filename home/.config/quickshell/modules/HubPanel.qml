import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth

//--- HUB (deck) -------------------------------------------------------
//One surface: HOME / NETWORK / BLUETOOTH; ←/→ or Tab switch sections, Esc or an outside click closes
PanelWindow {
    id: win

    readonly property bool open: HubBridge.open
    readonly property int panelW: 1000
    readonly property int panelH: 640
    readonly property int secIdx: HubBridge.indexOf(HubBridge.section)

    //first Wi-Fi device, null when there is none
    readonly property var wifiDev: {
        var v = Networking.devices.values
        for (var i = 0; i < v.length; i++)
            if (v[i].type === DeviceType.Wifi) return v[i]
        return null
    }
    readonly property var btAdapter: Bluetooth.defaultAdapter

    //network state
    property var pskNet: null            //network that is asking for a password
    property bool pskTried: false        //a password was already sent for it (so a repeat prompt means it was wrong)
    property string netError: ""

    //stable order: connected, then saved, then A-Z (so the ring never reshuffles under us)
    readonly property var sortedNets: {
        if (!wifiDev) return []
        var v = wifiDev.networks.values.filter(function(n) { return n.name !== "" })
        v.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.known !== b.known) return a.known ? -1 : 1
            return a.name.localeCompare(b.name)
        })
        return v
    }
    readonly property string connectedName: (sortedNets.length > 0 && sortedNets[0].connected) ? sortedNets[0].name : ""
    readonly property var wifiItems: sortedNets.map(function(n) {
        var pct = Math.round(n.signalStrength * 100)
        return {
            key: n.name,
            label: n.name,
            sub: n.stateChanging ? "CONNECTING..." : (pct + "%" + (n.connected ? "  CONNECTED" : (n.known ? "  SAVED" : ""))),
            level: n.signalStrength,
            kind: n.connected ? "active" : (n.known ? "known" : "new"),
            aps: scanner.bySsid[n.name] || []
        }
    })
    //access points of the selected network, strongest first
    readonly property var selAps: {
        var it = netDial.curItem
        if (!it || !it.aps) return []
        return it.aps.slice().sort(function(a, b) { return b.signal - a.signal })
    }

    //per-channel stats for the occupancy chart
    readonly property var chanStats: {
        var m = {}
        var list = scanner.aps
        var selChans = {}
        var cur = netDial.curItem
        if (cur && cur.aps) {
            for (var s = 0; s < cur.aps.length; s++) selChans[cur.aps[s].chan] = true
        }
        for (var i = 0; i < list.length; i++) {
            var ap = list[i]
            if (!m[ap.chan]) m[ap.chan] = { chan: ap.chan, count: 0, maxSig: 0, inuse: false, sel: selChans[ap.chan] === true }
            var c = m[ap.chan]
            c.count++
            if (ap.signal > c.maxSig) c.maxSig = ap.signal
            if (ap.inuse) c.inuse = true
        }
        var out = []
        for (var k in m) out.push(m[k])
        out.sort(function(a, b) { return a.chan - b.chan })
        return out
    }

    //rows for the nearby-networks table
    readonly property var netRows: wifiItems.slice(0, 6).map(function(it) {
        var best = it.level
        var aps = it.aps || []
        for (var i = 0; i < aps.length; i++) if (aps[i].signal > best) best = aps[i].signal
        return { name: it.label, count: aps.length, best: best, kind: it.kind, sec: aps.length > 0 ? aps[0].sec.split(" ")[0] : "", key: it.key }
    })

    function activate(net) {
        netError = ""
        pskNet = null
        pskTried = false
        net.connect()
    }
    function selectedNet() {
        if (HubBridge.section !== "network") return null
        var i = netDial.cur
        return (i >= 0 && i < sortedNets.length) ? sortedNets[i] : null
    }
    function navigate(d) {
        if (HubBridge.section === "home") homeSec.navigate(d)
        else if (HubBridge.section === "network") netDial.step(d)
        else if (HubBridge.section === "bluetooth") btSec.step(d)
    }
    //left/right; inside HOME they move or adjust, elsewhere they switch sections
    function horizontal(d) {
        if (HubBridge.section === "home") homeSec.horizontal(d)
        else HubBridge.step(d)
    }
    //Enter: open the card; inside the card it is the main action
    function enterKey() {
        if (HubBridge.section === "home") { homeSec.enter(); return }
        if (HubBridge.section === "bluetooth") { btSec.enter(); return }
        if (HubBridge.section !== "network") return
        if (!netDial.opened) { netDial.toggleOpen(); return }
        var n = selectedNet()
        if (!n) return
        if (n.connected) n.disconnect()
        else activate(n)
    }
    function deleteKey() {
        if (HubBridge.section === "bluetooth") { btSec.del(); return }
        if (HubBridge.section !== "network" || !netDial.opened) return
        var n = selectedNet()
        if (n && n.known) n.forget()
    }

    onOpenChanged: {
        if (!open) {
            pskNet = null
            netError = ""
            netDial.opened = false
            btSec.closeCard()
        }
    }

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    //stay mapped while the close animation plays
    visible: open || body.opacity > 0.01

    IpcHandler {
        target: "hub"

        function toggle(): void { HubBridge.toggle() }
        function open(): void { HubBridge.open = true }
        function close(): void { HubBridge.close() }
        function section(name: string): void { HubBridge.openSection(name) }
    }

    //scan for Wi-Fi networks only while the NETWORK section is showing
    Binding {
        target: win.wifiDev
        property: "scannerEnabled"
        value: win.open && HubBridge.section === "network"
        when: win.wifiDev !== null
    }

    Timer {
        id: errTimer
        interval: 5000
        onTriggered: win.netError = ""
    }

    //leaving a section closes its open card and any password prompt
    Connections {
        target: HubBridge
        function onSectionChanged() {
            netDial.opened = false
            btSec.closeCard()
            win.pskNet = null
        }
    }

    WifiScanner {
        id: scanner
        active: win.open && HubBridge.section === "network"
        liveSignal: (win.sortedNets.length > 0 && win.sortedNets[0].connected) ? win.sortedNets[0].signalStrength : 0
    }

    //one listener per network: a secured network asks for a password, other failures show an error
    Instantiator {
        model: win.sortedNets
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) {
                if (reason === ConnectionFailReason.NoSecrets) {
                    win.pskNet = modelData
                } else {
                    win.netError = "CONNECTION FAILED"
                    errTimer.restart()
                }
            }
        }
    }

    //slots: each section lives in one, sliding in the direction of travel
    component Slot: SlideView {
        property int idx: 0
        anchors.fill: parent
        active: HubBridge.indexOf(HubBridge.section) === idx
        dir: HubBridge.indexOf(HubBridge.section) > idx ? -1 : 1
    }
    component Mono: Text {
        font.family: "monospace"
        font.pixelSize: 12
        color: Theme.textMain
    }

    //outside click closes
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: HubBridge.close()
    }

    Item {
        id: body
        width: win.panelW
        height: win.panelH
        anchors.centerIn: parent
        focus: win.open

        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : Theme.popScale
        transformOrigin: Item.Center
        transform: Translate {
            y: win.open ? 0 : 14
            Behavior on y {
                NumberAnimation {
                    duration: win.open ? Theme.durSlow : Theme.durNormal
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
                }
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: win.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: win.open ? Theme.durSlow : Theme.durNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: win.open ? Theme.curveOut : Theme.curveIn
            }
        }

        Keys.enabled: win.pskNet === null             //while a password is typed, the text field owns the keyboard
        Keys.onEscapePressed: {
            if (HubBridge.section === "network" && netDial.opened) netDial.opened = false
            else if (HubBridge.section === "bluetooth" && btSec.opened) btSec.closeCard()
            else HubBridge.close()
        }
        Keys.onLeftPressed: win.horizontal(-1)
        Keys.onRightPressed: win.horizontal(1)
        Keys.onTabPressed: HubBridge.step(1)
        Keys.onBacktabPressed: HubBridge.step(-1)
        Keys.onUpPressed: win.navigate(-1)
        Keys.onDownPressed: win.navigate(1)
        Keys.onReturnPressed: win.enterKey()
        Keys.onEnterPressed: win.enterKey()
        Keys.onDeletePressed: win.deleteKey()

        NotificationFrame {
            anchors.fill: parent
            baseColor: Theme.barBg
            accentColor: Theme.border
            glowColor: Theme.textMain
        }

        //swallow clicks on empty panel areas so they don't reach the backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        //--- tabs with a gliding underline ------------------------------------------
        Item {
            id: header
            anchors.top: parent.top
            anchors.topMargin: 18
            anchors.left: parent.left
            anchors.leftMargin: 24
            anchors.right: parent.right
            anchors.rightMargin: 24
            height: 24

            Row {
                id: tabRow
                spacing: 28
                Repeater {
                    id: tabRep
                    model: HubBridge.sections
                    delegate: Item {
                        id: tab
                        required property var modelData
                        readonly property bool active: HubBridge.section === modelData.key
                        width: tabLbl.implicitWidth
                        height: header.height

                        Text {
                            id: tabLbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.label
                            color: (tab.active || tabMouse.containsMouse) ? Theme.textMain : Theme.textMuted
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            font.letterSpacing: 2
                            Behavior on color { ColorAnimation{ duration: Theme.durFast } }
                        }
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: HubBridge.section = tab.modelData.key
                        }
                    }
                }
            }

            Rectangle {
                readonly property Item cur: tabRep.count > 0 ? tabRep.itemAt(win.secIdx) : null
                y: header.height - 2
                height: 2
                x: cur ? cur.x : 0
                width: cur ? cur.width : 0
                color: Theme.accent
                Behavior on x {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durPage
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveOut
                    }
                }
            }

            Mono {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: HubBridge.section === "home" ? "TAB SWITCH   ESC CLOSE" : "← → SWITCH   ESC CLOSE"
                color: Theme.faint
                font.pixelSize: 9
                font.letterSpacing: 1
            }
        }

        //--- sections ------------------------------------------------------
        Item {
            id: stack
            anchors.top: header.bottom
            anchors.topMargin: 20
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            anchors.left: parent.left
            anchors.leftMargin: 24
            anchors.right: parent.right
            anchors.rightMargin: 24

            Slot {
                idx: 0
                HomeSection {
                    id: homeSec
                    anchors.fill: parent
                    adapter: win.btAdapter
                    wifiName: win.connectedName
                    active: win.open && HubBridge.section === "home"
                }
            }

            //--- NETWORK: the dial ------------------------------------------------------
            Slot {
                idx: 1

                Item {
                    anchors.fill: parent

                    DialView {
                        id: netDial
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height - 150            //the bottom strip is reserved for the data panels
                        trace: scanner.trace
                        items: win.wifiItems
                        online: Networking.wifiEnabled && win.connectedName !== ""
                        coreTitle: "THIS DEVICE"
                        coreSub: !Networking.wifiEnabled ? "WI-FI OFF" : (win.connectedName !== "" ? win.connectedName : "NOT CONNECTED")
                        onOpenedChanged: if (!opened) {
                            win.pskNet = null
                            body.forceActiveFocus()
                        }

                        //card for the selected network
                        Item {
                            id: netCard
                            anchors.fill: parent

                            readonly property var net: win.selectedNet()
                            readonly property bool asking: win.pskNet !== null && win.pskNet === net
                            readonly property bool busy: net !== null && net.stateChanging

                            function submitPsk() {
                                var p = pskInput.text
                                if (p === "" || net === null) return
                                win.pskTried = true
                                win.pskNet = null
                                body.forceActiveFocus()
                                net.connectWithPsk(p)
                            }
                            onAskingChanged: if (asking) {
                                pskInput.text = ""
                                pskInput.forceActiveFocus()
                            }

                            Column {
                                width: parent.width
                                spacing: 12

                                Mono {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    color: win.netError !== "" ? Theme.hudHot : Theme.textMuted
                                    font.pixelSize: 11
                                    font.letterSpacing: 1
                                    text: win.netError !== "" ? win.netError
                                        : (netCard.net ? Math.round(netCard.net.signalStrength * 100) + "% SIGNAL   " + (netCard.net.connected ? "CONNECTED" : (netCard.net.known ? "SAVED" : "NOT SAVED")) : "")
                                }

                                Row {
                                    spacing: 8
                                    HudButton {
                                        visible: netCard.net !== null && !netCard.net.connected
                                        width: 110
                                        height: 30
                                        primary: true
                                        label: netCard.busy ? "..." : "CONNECT"
                                        onClicked: win.activate(netCard.net)
                                    }
                                    HudButton {
                                        visible: netCard.net !== null && netCard.net.connected
                                        width: 124
                                        height: 30
                                        label: "DISCONNECT"
                                        onClicked: netCard.net.disconnect()
                                    }
                                    HudButton {
                                        visible: netCard.net !== null && netCard.net.known
                                        width: 90
                                        height: 30
                                        danger: true
                                        label: "FORGET"
                                        onClicked: netCard.net.forget()
                                    }
                                }

                                //inline password prompt
                                Item {
                                    width: parent.width
                                    height: netCard.asking ? 40 : 0
                                    opacity: netCard.asking ? 1 : 0
                                    clip: true
                                    Behavior on height {
                                        NumberAnimation {
                                            duration: Theme.durNormal
                                            easing.type: Easing.BezierSpline
                                            easing.bezierCurve: Theme.curveOut
                                        }
                                    }
                                    Behavior on opacity { NumberAnimation { duration: Theme.durNormal } }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: joinBtn.left
                                        anchors.rightMargin: 8
                                        height: 32
                                        color: Theme.field
                                        border.width: 1
                                        border.color: pskInput.activeFocus ? Theme.accent : Theme.border

                                        TextInput {
                                            id: pskInput
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            echoMode: TextInput.Password
                                            color: Theme.textMain
                                            selectionColor: Theme.accent
                                            font.family: "monospace"
                                            font.pixelSize: 13
                                            clip: true
                                            selectByMouse: true
                                            Keys.onReturnPressed: netCard.submitPsk()
                                            Keys.onEnterPressed: netCard.submitPsk()
                                            Keys.onEscapePressed: {
                                                win.pskNet = null
                                                body.forceActiveFocus()
                                            }
                                        }
                                        Mono {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: pskInput.text === ""
                                            text: win.pskTried ? "wrong password? try again" : "password"
                                            color: win.pskTried ? Theme.hudHot : Theme.faint
                                        }
                                    }
                                    HudButton {
                                        id: joinBtn
                                        anchors.right: parent.right
                                        width: 70
                                        height: 32
                                        label: "JOIN"
                                        primary: true
                                        onClicked: netCard.submitPsk()
                                    }
                                }

                                Mono {
                                    text: (netCard.net !== null && netCard.net.connected) ? "↵ DISCONNECT   ESC BACK" : "↵ CONNECT   DEL FORGET   ESC BACK"
                                    color: Theme.faint
                                    font.pixelSize: 9
                                    font.letterSpacing: 1
                                }
                            }
                        }
                    }

                    //--- access points of the selected network (fades out when the card opens)
                    Column {
                        id: apTable
                        x: 770
                        y: netDial.height / 2 - 70
                        width: 182
                        spacing: 4
                        opacity: 1 - netDial.openT
                        visible: opacity > 0.01 && win.selAps.length > 0

                        Mono { text: "ACCESS POINTS  " + win.selAps.length; color: Theme.textMuted; font.pixelSize: 9; font.letterSpacing: 2 }
                        Rectangle { width: parent.width; height: 1; color: Theme.hairline }
                        Repeater {
                            model: win.selAps.slice(0, 8)
                            delegate: Item {
                                required property var modelData
                                width: apTable.width
                                height: 14
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 3
                                    width: Math.max(2, modelData.signal * 40)
                                    color: modelData.inuse ? Theme.accent : Theme.textMuted
                                }
                                Mono {
                                    x: 46
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.pixelSize: 9
                                    color: modelData.inuse ? Theme.text : Theme.textMuted
                                    text: "CH" + modelData.chan + (modelData.freq >= 4900 ? " 5G " : " 2G ") + Math.round(modelData.signal * 100) + "%"
                                }
                                Mono {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.pixelSize: 8
                                    color: Theme.faint
                                    text: modelData.bssid.slice(-5)
                                }
                            }
                        }
                    }

                    //--- bottom strip: three data panels, all from the real scan
                    Row {
                        id: strip
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 138
                        spacing: 12
                        readonly property real pw: (width - 24) / 3

                        DataPanel {
                            width: strip.pw
                            height: parent.height
                            title: "CHANNEL OCCUPANCY"
                            tag: win.chanStats.length + " CH   " + scanner.aps.length + " AP"

                            Row {
                                id: chBars
                                anchors.fill: parent
                                spacing: 4
                                readonly property real bw: Math.max(5, Math.min(18, (width - 4 * Math.max(0, win.chanStats.length - 1)) / Math.max(1, win.chanStats.length)))

                                Repeater {
                                    model: win.chanStats
                                    delegate: Item {
                                        required property var modelData
                                        width: chBars.bw
                                        height: chBars.height
                                        Rectangle {
                                            anchors.bottom: chLbl.top
                                            anchors.bottomMargin: 2
                                            width: parent.width
                                            height: Math.max(2, (parent.height - 14) * modelData.maxSig)
                                            color: modelData.inuse ? Theme.accent : (modelData.sel ? Theme.text : Theme.textMuted)
                                            opacity: modelData.inuse || modelData.sel ? 1 : 0.55
                                        }
                                        Mono {
                                            id: chLbl
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            visible: chBars.bw >= 10
                                            font.pixelSize: 8
                                            color: Theme.textMuted
                                            text: modelData.chan
                                        }
                                    }
                                }
                            }
                        }

                        DataPanel {
                            width: strip.pw
                            height: parent.height
                            title: "SIGNAL TRACE"
                            tag: win.connectedName !== "" ? "NOW " + Math.round(scanner.liveSignal * 100) + "%" : "OFFLINE"

                            Canvas {
                                id: spark
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.reset()
                                    var w = width
                                    var h = height
                                    var tr = scanner.trace
                                    var mu = Theme.textMuted
                                    var ac = Theme.accent
                                    ctx.lineWidth = 1
                                    ctx.strokeStyle = Qt.rgba(mu.r, mu.g, mu.b, 0.18)
                                    for (var g = 0; g < 4; g++) {
                                        var gy = 4 + g * (h - 8) / 3
                                        ctx.beginPath()
                                        ctx.moveTo(0, gy)
                                        ctx.lineTo(w, gy)
                                        ctx.stroke()
                                    }
                                    if (tr.length < 2) return
                                    var dx = w / (scanner.traceLen - 1)
                                    function px(i) { return w - (tr.length - 1 - i) * dx }
                                    function py(v) { return h - 4 - v * (h - 8) }
                                    ctx.beginPath()
                                    ctx.moveTo(px(0), h - 4)
                                    for (var i = 0; i < tr.length; i++) ctx.lineTo(px(i), py(tr[i]))
                                    ctx.lineTo(px(tr.length - 1), h - 4)
                                    ctx.closePath()
                                    ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.14)
                                    ctx.fill()
                                    ctx.lineWidth = 1.5
                                    ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, 1)
                                    ctx.beginPath()
                                    for (var j = 0; j < tr.length; j++) {
                                        if (j === 0) ctx.moveTo(px(j), py(tr[j]))
                                        else ctx.lineTo(px(j), py(tr[j]))
                                    }
                                    ctx.stroke()
                                }
                                Connections {
                                    target: scanner
                                    function onTraceChanged() { spark.requestPaint() }
                                }
                                Connections {
                                    target: Theme
                                    function onAccentChanged() { spark.requestPaint() }
                                }
                            }
                        }

                        DataPanel {
                            width: strip.pw
                            height: parent.height
                            title: "NEARBY NETWORKS"
                            tag: win.wifiItems.length + " SSID"

                            Column {
                                anchors.fill: parent
                                spacing: 2
                                Repeater {
                                    model: win.netRows
                                    delegate: Item {
                                        id: nrow
                                        required property var modelData
                                        readonly property bool isSel: netDial.curItem !== null && netDial.curItem.key === modelData.key
                                        width: parent.width
                                        height: 14
                                        Rectangle {
                                            visible: nrow.isSel
                                            width: 2
                                            height: parent.height
                                            color: Theme.accent
                                        }
                                        Mono {
                                            x: 8
                                            width: 120
                                            elide: Text.ElideRight
                                            font.pixelSize: 9
                                            color: modelData.kind === "active" ? Qt.lighter(Theme.accent, 1.5) : (nrow.isSel ? Theme.text : Theme.textMuted)
                                            text: modelData.name
                                        }
                                        Mono {
                                            x: 134
                                            font.pixelSize: 9
                                            color: Theme.textMuted
                                            text: modelData.count > 0 ? modelData.count + " AP" : "-"
                                        }
                                        Mono {
                                            x: 172
                                            font.pixelSize: 9
                                            color: Theme.textMuted
                                            text: Math.round(modelData.best * 100) + "%"
                                        }
                                        Mono {
                                            anchors.right: parent.right
                                            font.pixelSize: 8
                                            color: Theme.faint
                                            text: modelData.sec
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Mono {
                        id: wifiTitle
                        anchors.left: parent.left
                        anchors.top: parent.top
                        text: "WI-FI"
                        font.bold: true
                        font.pixelSize: 15
                        font.letterSpacing: 2
                    }
                    Mono {
                        anchors.left: wifiTitle.right
                        anchors.leftMargin: 14
                        anchors.verticalCenter: wifiTitle.verticalCenter
                        color: win.netError !== "" ? Theme.hudHot : Theme.textMuted
                        font.pixelSize: 10
                        font.letterSpacing: 1
                        text: !Networking.wifiHardwareEnabled ? "SWITCHED OFF BY HARDWARE"
                            : !Networking.wifiEnabled ? ""
                            : (win.wifiDev && win.wifiDev.scannerEnabled ? "SCANNING..." : "")
                    }
                    HudButton {
                        id: wifiToggle
                        anchors.right: parent.right
                        anchors.top: parent.top
                        width: 72
                        height: 26
                        label: Networking.wifiEnabled ? "ON" : "OFF"
                        active: Networking.wifiEnabled
                        dim: !Networking.wifiHardwareEnabled
                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    }

                    Mono {
                        x: 440
                        y: netDial.height / 2 - 8
                        visible: netDial.n === 0
                        text: Networking.wifiEnabled ? "NO NETWORKS FOUND" : "WI-FI IS OFF"
                        color: Theme.faint
                        font.letterSpacing: 2
                    }
                    Mono {
                        anchors.right: wifiToggle.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: wifiToggle.verticalCenter
                        text: "↑↓ / SCROLL   ↵ OPEN"
                        color: Theme.faint
                        font.pixelSize: 9
                        font.letterSpacing: 1
                    }
                }
            }

            Slot {
                idx: 2
                BluetoothSection {
                    id: btSec
                    anchors.fill: parent
                    adapter: win.btAdapter
                    active: win.open && HubBridge.section === "bluetooth"
                }
            }
        }
    }
}