import QtQml
import QtQuick
import Quickshell.Bluetooth

//--- BLUETOOTH SECTION -----------------------------------------------------------
//The Bluetooth tab: a dial of devices, a card with actions, and three data panels; Same engine as the Wi-Fi tab
Item {
    id: bt

    property var adapter: null            //BluetoothAdapter or null
    property bool active: false           //hub open and this section showing
    readonly property bool opened: btDial.opened

    component Mono: Text {
        font.family: "monospace"
        font.pixelSize: 12
        color: Theme.textMain
    }

    property string btError: ""
    Timer {
        id: btErrTimer
        interval: 7000
        onTriggered: bt.btError = ""
    }

    function isBusy(d) {
        return d !== null && (d.pairing || d.state === BluetoothDeviceState.Connecting)
    }

    //reports attempts that end without a connection or a pairing
    Instantiator {
        model: bt.devs
        delegate: Connections {
            required property var modelData
            property bool tryingConnect: false
            property bool tryingPair: false
            target: modelData
            function onStateChanged() {
                if (modelData.state === BluetoothDeviceState.Connecting) {
                    tryingConnect = true
                } else if (tryingConnect) {
                    tryingConnect = false
                    if (!modelData.connected) {
                        bt.btError = "COULD NOT CONNECT - IS IT ON, IN RANGE AND FREE OF OTHER DEVICES?"
                        btErrTimer.restart()
                    }
                }
            }
            function onPairingChanged() {
                if (modelData.pairing) {
                    tryingPair = true
                } else if (tryingPair) {
                    tryingPair = false
                    if (!modelData.paired) {
                        bt.btError = "PAIRING FAILED - PUT THE DEVICE IN PAIRING MODE AND TRY AGAIN"
                        btErrTimer.restart()
                    } else {
                        modelData.trusted = true
                        modelData.connect()
                    }
                }
            }
        }
    }

    //--- key handling is driven from the hub
    function step(d) { btDial.step(d) }
    function closeCard() { btDial.opened = false }
    function enter() {
        if (!btDial.opened) { btDial.toggleOpen(); return }
        var d = bt.sel
        if (!d || bt.isBusy(d)) return
        bt.btError = ""
        if (d.connected) d.disconnect()
        else if (d.paired) d.connect()
        else d.pair()
    }
    function del() {
        var d = bt.sel
        if (btDial.opened && d && d.paired) d.forget()
    }

    //--- data
    readonly property var devs: {
        if (!adapter) return []
        var v = adapter.devices.values.filter(function(d) {
            return d.paired || d.connected || !/^([0-9A-F]{2}-){5}[0-9A-F]{2}$/i.test(d.name)
        })
        v.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return a.name.localeCompare(b.name)
        })
        return v
    }
    readonly property var sel: (adapter && btDial.n > 0 && btDial.cur < devs.length) ? devs[btDial.cur] : null

    function glyph(icon) {
        if (!icon) return "\uf293"
        if (icon.indexOf("headset") >= 0 || icon.indexOf("headphone") >= 0) return "\uf025"
        if (icon.indexOf("keyboard") >= 0) return "\uf11c"
        if (icon.indexOf("mouse") >= 0) return "\uf245"
        if (icon.indexOf("phone") >= 0) return "\uf10b"
        if (icon.indexOf("computer") >= 0) return "\uf108"
        if (icon.indexOf("gaming") >= 0 || icon.indexOf("joystick") >= 0) return "\uf11b"
        if (icon.indexOf("audio") >= 0) return "\uf028"
        return "\uf293"
    }
    function stateText(d) {
        if (d.pairing) return "PAIRING..."
        if (d.state === BluetoothDeviceState.Connecting) return "CONNECTING..."
        if (d.connected) return "CONNECTED"
        return d.paired ? "PAIRED" : "NEW"
    }

    readonly property var devItems: devs.map(function(d) {
        var nm = d.name !== "" ? d.name : d.address
        var bat = (d.connected && d.batteryAvailable) ? "  " + Math.round(d.battery * 100) + "%" : ""
        return {
            key: d.address,
            label: glyph(d.icon) + "  " + nm,
            name: nm,
            sub: stateText(d) + bat,
            level: d.connected ? 1.0 : (d.paired ? 0.62 : 0.34),
            kind: d.connected ? "active" : (d.paired ? "known" : "new"),
            aps: []
        }
    })

    readonly property var stats: {
        var c = 0
        var p = 0
        var t = 0
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].connected) c++
            if (devs[i].paired) p++
            if (devs[i].trusted) t++
        }
        return { total: devs.length, connected: c, paired: p, trusted: t }
    }
    readonly property var batDevs: devs.filter(function(d) { return d.connected && d.batteryAvailable })

    //discover only while this is on screen
    Binding {
        target: bt.adapter
        property: "discovering"
        value: bt.active && bt.adapter !== null && bt.adapter.enabled
        when: bt.adapter !== null
    }

    //--- the dial
    DialView {
        id: btDial
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height - 150
        items: bt.devItems
        online: bt.adapter !== null && bt.adapter.enabled && bt.stats.connected > 0
        scanning: bt.adapter !== null && bt.adapter.discovering
        coreTitle: "THIS DEVICE"
        coreSub: !bt.adapter ? "NO ADAPTER"
            : !bt.adapter.enabled ? "BLUETOOTH OFF"
            : (bt.stats.connected === 0 ? "NO DEVICE"
            : (bt.stats.connected === 1 ? bt.devs[0].name : bt.stats.connected + " CONNECTED"))

        //card for the selected device
        Item {
            id: card
            anchors.fill: parent
            readonly property var d: bt.sel
            readonly property bool busy: bt.isBusy(d)

            Column {
                width: parent.width
                spacing: 12

                Mono {
                    width: parent.width
                    elide: Text.ElideRight
                    color: bt.btError !== "" ? Theme.hudHot : Theme.textMuted
                    font.pixelSize: 11
                    font.letterSpacing: 1
                    text: bt.btError !== "" ? bt.btError : (card.d ? (bt.stateText(card.d) + (card.d.batteryAvailable ? "   BATTERY " + Math.round(card.d.battery * 100) + "%" : "") + (card.d.trusted ? "   TRUSTED" : "")) : "")
                }

                Row {
                    spacing: 8
                    HudButton {
                        visible: card.d !== null && !card.d.paired
                        width: 110
                        height: 30
                        primary: true
                        dim: card.busy
                        label: (card.d !== null && card.d.pairing) ? "PAIRING..." : "PAIR"
                        onClicked: { bt.btError = ""; card.d.pair() }
                    }
                    HudButton {
                        visible: card.d !== null && card.d.paired && !card.d.connected
                        width: 110
                        height: 30
                        primary: true
                        dim: card.busy
                        label: "CONNECT"
                        onClicked: { bt.btError = ""; card.d.connect() }
                    }
                    HudButton {
                        visible: card.d !== null && card.d.connected
                        width: 124
                        height: 30
                        dim: card.busy
                        label: "DISCONNECT"
                        onClicked: card.d.disconnect()
                    }
                    HudButton {
                        visible: card.d !== null && card.d.paired
                        width: 90
                        height: 30
                        dim: card.busy
                        active: card.d !== null && card.d.trusted
                        label: (card.d !== null && card.d.trusted) ? "TRUSTED" : "TRUST"
                        onClicked: card.d.trusted = !card.d.trusted
                    }
                    HudButton {
                        visible: card.d !== null && card.d.paired
                        width: 90
                        height: 30
                        dim: card.busy
                        danger: true
                        label: "FORGET"
                        onClicked: card.d.forget()
                    }
                    HudButton {
                        visible: card.busy
                        width: 90
                        height: 30
                        label: "CANCEL"
                        onClicked: { if (card.d.pairing) card.d.cancelPair(); else card.d.disconnect() }
                    }
                }

                Mono {
                    text: (card.d !== null && card.d.connected) ? "↵ DISCONNECT   DEL FORGET   ESC BACK"
                        : ((card.d !== null && card.d.paired) ? "↵ CONNECT   DEL FORGET   ESC BACK" : "↵ PAIR   ESC BACK")
                    color: Theme.faint
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
            }
        }
    }

    //--- header
    Mono {
        id: btTitle
        anchors.left: parent.left
        anchors.top: parent.top
        text: "BLUETOOTH"
        font.bold: true
        font.pixelSize: 15
        font.letterSpacing: 2
    }
    Mono {
        anchors.left: btTitle.right
        anchors.leftMargin: 14
        anchors.verticalCenter: btTitle.verticalCenter
        color: Theme.textMuted
        font.pixelSize: 10
        font.letterSpacing: 1
        text: !bt.adapter ? "NO ADAPTER" : (!bt.adapter.enabled ? "" : (bt.adapter.discovering ? "DISCOVERING..." : ""))
    }
    HudButton {
        id: btToggle
        anchors.right: parent.right
        anchors.top: parent.top
        width: 72
        height: 26
        label: (bt.adapter && bt.adapter.enabled) ? "ON" : "OFF"
        active: bt.adapter !== null && bt.adapter.enabled
        dim: bt.adapter === null
        onClicked: bt.adapter.enabled = !bt.adapter.enabled
    }
    Mono {
        anchors.right: btToggle.left
        anchors.rightMargin: 14
        anchors.verticalCenter: btToggle.verticalCenter
        text: "↑↓ / SCROLL   ↵ OPEN"
        color: Theme.faint
        font.pixelSize: 9
        font.letterSpacing: 1
    }
    Mono {
        x: 440
        y: btDial.height / 2 - 8
        visible: btDial.n === 0
        text: !bt.adapter ? "NO BLUETOOTH ADAPTER" : (!bt.adapter.enabled ? "BLUETOOTH IS OFF" : "NO DEVICES")
        color: Theme.faint
        font.letterSpacing: 2
    }

    //--- details of the selected device (fades out when the card opens)
    Column {
        id: detail
        x: 770
        y: btDial.height / 2 - 60
        width: 182
        spacing: 5
        opacity: 1 - btDial.openT
        visible: opacity > 0.01 && bt.sel !== null

        Mono { text: "DEVICE"; color: Theme.textMuted; font.pixelSize: 9; font.letterSpacing: 2 }
        Rectangle { width: parent.width; height: 1; color: Theme.hairline }
        Repeater {
            model: bt.sel ? [
                { k: "ADDRESS", v: bt.sel.address },
                { k: "TYPE", v: bt.sel.icon !== "" ? bt.sel.icon : "unknown" },
                { k: "PAIRED", v: bt.sel.paired ? "YES" : "NO" },
                { k: "TRUSTED", v: bt.sel.trusted ? "YES" : "NO" },
                { k: "BATTERY", v: bt.sel.batteryAvailable ? Math.round(bt.sel.battery * 100) + "%" : "-" }
            ] : []
            delegate: Item {
                required property var modelData
                width: detail.width
                height: 14
                Mono {
                    font.pixelSize: 9
                    color: Theme.textMuted
                    text: modelData.k
                }
                Mono {
                    anchors.right: parent.right
                    width: 120
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    font.pixelSize: 9
                    color: Theme.text
                    text: modelData.v
                }
            }
        }
    }

    //--- bottom strip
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
            title: "DEVICES"
            tag: bt.stats.total + " TOTAL"

            Column {
                anchors.fill: parent
                spacing: 2
                Repeater {
                    model: bt.devItems.slice(0, 6)
                    delegate: Item {
                        id: drow
                        required property var modelData
                        readonly property bool isSel: btDial.curItem !== null && btDial.curItem.key === modelData.key
                        width: parent.width
                        height: 14
                        Rectangle {
                            visible: drow.isSel
                            width: 2
                            height: parent.height
                            color: Theme.accent
                        }
                        Mono {
                            x: 8
                            width: 150
                            elide: Text.ElideRight
                            font.pixelSize: 9
                            color: modelData.kind === "active" ? Qt.lighter(Theme.accent, 1.5) : (drow.isSel ? Theme.text : Theme.textMuted)
                            text: modelData.label
                        }
                        Mono {
                            anchors.right: parent.right
                            font.pixelSize: 8
                            color: Theme.faint
                            text: modelData.sub
                        }
                    }
                }
            }
        }

        DataPanel {
            width: strip.pw
            height: parent.height
            title: "BATTERY"
            tag: bt.batDevs.length + " REPORTING"

            Column {
                anchors.fill: parent
                spacing: 6
                Mono {
                    visible: bt.batDevs.length === 0
                    text: "NO CONNECTED DEVICE REPORTS A BATTERY"
                    color: Theme.faint
                    font.pixelSize: 9
                }
                Repeater {
                    model: bt.batDevs.slice(0, 4)
                    delegate: Item {
                        required property var modelData
                        width: parent.width
                        height: 18
                        Mono {
                            width: 120
                            elide: Text.ElideRight
                            font.pixelSize: 9
                            color: Theme.textMuted
                            text: modelData.name
                        }
                        Rectangle {
                            x: 126
                            y: 5
                            width: parent.width - 126 - 36
                            height: 6
                            color: Theme.border
                            Rectangle {
                                height: parent.height
                                width: parent.width * modelData.battery
                                color: modelData.battery < 0.2 ? Theme.hudHot : Theme.accent
                            }
                        }
                        Mono {
                            anchors.right: parent.right
                            font.pixelSize: 9
                            color: Theme.text
                            text: Math.round(modelData.battery * 100) + "%"
                        }
                    }
                }
            }
        }

        DataPanel {
            width: strip.pw
            height: parent.height
            title: "ADAPTER"
            tag: !bt.adapter ? "NONE" : (bt.adapter.enabled ? "POWERED" : "OFF")

            Column {
                anchors.fill: parent
                spacing: 3
                Repeater {
                    model: [
                        { k: "DISCOVERY", v: (bt.adapter !== null && bt.adapter.discovering) ? "ON" : "OFF" },
                        { k: "KNOWN DEVICES", v: String(bt.stats.total) },
                        { k: "PAIRED", v: String(bt.stats.paired) },
                        { k: "CONNECTED", v: String(bt.stats.connected) },
                        { k: "TRUSTED", v: String(bt.stats.trusted) }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: parent.width
                        height: 14
                        Mono { font.pixelSize: 9; color: Theme.textMuted; text: modelData.k }
                        Mono { anchors.right: parent.right; font.pixelSize: 9; color: Theme.text; text: modelData.v }
                    }
                }
            }
        }
    }
}