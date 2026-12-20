import Quickshell
import Quickshell.Io
import QtQuick

//--- LOCK SETTINGS: scene, transition, clock, palette, gamma, test --------------------------------------------
//All values live in the LockSettings singleton; changes apply from the next lock
Item {
    id: root

    property var scenes: []
    readonly property var paletteKeys: ["teal", "amber", "green", "ice", "mono", "crimson", "auto"]
    readonly property string home: Quickshell.env("HOME") || ""

    function label(name) { return name.replace(/^ascii:/, "").toUpperCase() }

    function refresh() {
        listProc.running = false
        listProc.command = [root.home + "/.local/bin/ascii-forge", "list", "--names"]
        listProc.running = true
    }

    //Closes the panel first so it doesn't end up in the lock's screenshot, then lock for real
    function testLock() {
        LockSettingsBridge.close()
        testProc.running = false
        testProc.command = ["sh", "-c", "sleep 0.5 && " + root.home + "/.local/bin/rice-lock"]
        testProc.running = true
    }

    onVisibleChanged: if (visible) refresh()
    Component.onCompleted: refresh()

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var s = lines[i].trim()
                    if (s.length > 0 && s.indexOf(" ") < 0 && out.indexOf(s) < 0) out.push(s)
                }
                root.scenes = out
            }
        }
    }

    Process { id: testProc }

    Column {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        //--- SCENE
        Column {
            width: parent.width
            spacing: 4

            Text {
                text: "SCENE"
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }

            ListView {
                id: sceneList
                width: parent.width
                height: 150
                clip: true
                spacing: 4
                model: root.scenes

                delegate: Rectangle {
                    id: row
                    required property string modelData
                    readonly property bool on: LockSettings.scene === modelData
                    width: sceneList.width
                    height: 30
                    color: on ? Theme.textMain : (rm.containsMouse ? Theme.surface : "transparent")
                    border.color: on ? Theme.textMain : Theme.border
                    border.width: 1

                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.label(row.modelData)
                        color: row.on ? Theme.barBg : Theme.textMain
                        font.family: "monospace"
                        font.pixelSize: 12
                        font.letterSpacing: 2
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.indexOf("ascii:") === 0 ? "FRAMES" : "LIVE"
                        color: row.on ? Theme.border : Theme.dim
                        font.family: "monospace"
                        font.pixelSize: 9
                        font.letterSpacing: 1
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: LockSettings.set("scene", row.modelData)
                    }
                }
            }
        }

        //--- TRANSITION
        PanelSegments {
            width: parent.width
            label: "TRANSITION"
            options: [ { key: "dissolve", text: "DISSOLVE" }, { key: "shutter", text: "SHUTTER" } ]
            current: LockSettings.transition
            onPicked: (key) => LockSettings.set("transition", key)
        }

        //--- CLOCK
        PanelSegments {
            width: parent.width
            label: "CLOCK FORMAT"
            options: [ { key: "12h", text: "12 HOUR" }, { key: "24h", text: "24 HOUR" } ]
            current: LockSettings.use24h ? "24h" : "12h"
            onPicked: (key) => LockSettings.set("use24h", key === "24h")
        }

        //--- PALETTE
        Column {
            width: parent.width
            spacing: 4

            Text {
                text: "PALETTE  ·  " + LockSettings.palette.toUpperCase()
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }

            Row {
                spacing: 8

                Repeater {
                    model: root.paletteKeys

                    delegate: Rectangle {
                        id: sw
                        required property string modelData
                        readonly property var c: LockSettings.palettes[modelData]
                        readonly property bool on: LockSettings.palette === modelData
                        width: (root.width - 6 * 8) / 7
                        height: 34
                        color: swm.containsMouse ? Theme.surface : Theme.field
                        border.color: on ? Theme.textMain : Theme.border
                        border.width: on ? 2 : 1

                        Row {
                            anchors.centerIn: parent
                            spacing: 3
                            Rectangle { width: 12; height: 18; color: sw.c.scene }
                            Rectangle { width: 12; height: 18; color: sw.c.ghost }
                            Rectangle { width: 12; height: 18; color: sw.c.beam }
                        }
                        MouseArea {
                            id: swm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: LockSettings.set("palette", sw.modelData)
                        }
                    }
                }
            }
        }

        //--- GAMMA
        PanelStepper {
            width: parent.width
            label: "ASCII GAMMA  (ABOVE 1 = DARKER, BELOW 1 = BRIGHTER)"
            valueText: LockSettings.asciiGamma.toFixed(1)
            onMinus: LockSettings.set("asciiGamma", LockSettings.asciiGamma - 0.1)
            onPlus: LockSettings.set("asciiGamma", LockSettings.asciiGamma + 0.1)
        }

        //--- TEST
        PanelButton {
            width: parent.width
            label: "TEST LOCK  (LOCKS NOW, PASSWORD NEEDED)"
            danger: true
            onClicked:root.testLock()
        }

        Text {
            width: parent.width
            text: "Changes apply from the next lock. TEST LOCK closes this panel first so it is not in the screenshot"
            color: Theme.dim
            wrapMode: Text.Wrap
            font.family: "monospace"
            font.pixelSize: 9
            font.letterSpacing: 1
        }
    }
}