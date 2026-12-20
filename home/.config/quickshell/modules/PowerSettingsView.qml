import Quickshell
import Quickshell.Io
import QtQuick

//--- POWER SETTINGS: lock / screen off / sleep for battery and plugged in --------------------------------------------
//Values live in ~/.config/quickshell/power-policy.json, written by `rice-power set` (which also rewrites hypridle.conf and restarts hypridle)
Item {
    id: root

    readonly property string tool: (Quickshell.env("HOME") || "") + "/.local/bin/rice-power"
    readonly property var steps: [30, 60, 120, 300, 600, 900, 1800, 3600, 7200]      //seconds; 0 = never
    readonly property var rows: [
        { key: "lock", text: "LOCK AFTER" },
        { key: "screen_off", text: "SCREEN OFF AFTER" },
        { key: "sleep", text: "SLEEP AFTER" }
    ]

    property var policy: ({
        current: "ac",
        battery: { lock: 300, screen_off: 360, sleep: 900 },
        ac: { local: 300, screen_off: 0, sleep: 0 }
    })
    property var pending: ({})

    function fmt(sec) {
        if (sec <= 0) return "never"
        var h = Math.floor(sec / 3600)
        var m = Math.floor((sec % 3600) / 60)
        var s = sec % 60
        var out = ""
        if (h > 0) out += h + "h"
        if (m > 0) out += m + "m"
        if (s > 0) out += s + "s"
        return out
    }

    //dir > 0: next longer value (the longest one is followed by "never"); dir < 0: next shorter
    function stepValue(sec, dir) {
        var i
        if (dir > 0) {
            if (sec <= 0) return 0
            for ( i = 0; i < steps.length; i++) if (steps[i] > sec) return steps[i]
            return 0
        }
        if (sec <= 0) return steps[steps.length - 1]
        for (i = steps.length - 1; i >= 0; i--) if (steps[i] < sec) return steps[i]
        return steps[0]
    }

    function change(profile, key, dir) {
        var p = JSON.parse(JSON.stringify(policy))
        p[profile][key] = stepValue(p[profile][key], dir)
        policy = p
        var q = pending
        q[profile + "|" + key] = p[profile][key]
        pending = q
        flushTimer.restart()
    }

    function busy() { return flushTimer.running || Object.keys(pending).length > 0 }

    function flush() {

        var cmds = []
        for (var k in pending) {
            var parts = k.split("|")
            var v = pending[k]
            cmds.push("'" + tool + "' set " + parts[0] + " " + parts[1] + " " + (v === 0 ? "never" : v + "s"))
        }
        pending = ({})
        if (cmds.length === 0) return
        setProc.running = false
        setProc.command = ["sh", "-c", cmds.join(" ; ")]
        setProc.running = true
    }

    function refresh() {
        if (busy()) return
        showProc.running = false
        showProc.command = [tool, "show", "--json"]
        showProc.running = true
    }

    onVisibleChanged: if (visible) refresh()
    Component.onCompleted: refresh()

    Timer {
        id: flushTimer
        interval: 600
        onTriggered: root.flush()
    }

    Process {
        id: setProc
        onExited: root.refresh()
    }

    Process {
        id: showProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.busy()) return
                try {
                    var o = JSON.parse(text)
                    if (o.battery && o.ac) root.policy = o
                } catch (e) {
                    console.log("PowerSettingsView: could not read rice-power output")
                }
            }
        }
    }

    Column {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 16

        Repeater {
            model: [ { id: "battery", text: "ON BATTERY" }, { id: "ac", text: "PLUGGED IN" } ]

            delegate: Column {
                id: card
                required property var modelData
                readonly property bool isCurrent: root.policy.current === modelData.id
                readonly property var p: root.policy[modelData.id]
                readonly property bool warn: p.lock > 0 && p.screen_off > 0 && p.screen_off < p.lock
                width: root.width
                spacing: 4

                Row {
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.modelData.text
                        color: Theme.textMain
                        font.family: "monospace"
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        font.letterSpacing: 2
                    }
                    Rectangle {
                        visible: card.isCurrent
                        anchors.verticalCenter: parent.verticalCenter
                        height: 16
                        width: nowText.implicitWidth + 12
                        color: Theme.hudHot

                        Text {
                            id: nowText
                            anchors.centerIn: parent
                            text: "ACTIVE NOW"
                            color: Theme.barBg
                            font.family: "monospace"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                        }
                    }
                }

                Rectangle { width: card.width; height: 1; color: Theme.hairline }

                Repeater {
                    model: root.rows

                    delegate: PanelValueRow {
                        id: vr
                        required property var modelData
                        width: card.width
                        label: modelData.text
                        valueText: root.fmt(card.p[modelData.key])
                        onMinus: root.change(card.modelData.id, vr.modelData.key, -1)
                        onPlus: root.change(card.modelData.id, vr.modelData.key, 1)
                    }
                }

                Text {
                    visible: card.warn
                    width: card.width
                    text: "the screen turns off before the lock timeout"
                    color: Theme.danger
                    font.family: "monospace"
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
            }
        }

        Text {
            width: parent.width
            text: "NEVER keeps the lock screen visible and the machine awake. Changes applies right away (hypridle restarts). The lock itself always works, even when the screen-off and sleep timers are set to never"
            color: Theme.dim
            wrapMode: Text.Wrap
            font.family: "monospace"
            font.pixelSize: 9
            font.letterSpacing: 1
        }
    }
}