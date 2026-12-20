import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

Scope {
    id: root

    property string status: "ENTER PASSWORD"
    property bool failed: false
    property bool verifying: false
    property int lockSeq: 0
    property int keyActivity: 0
    property string lockedAt: ""
    readonly property bool use24h: LockSettings.use24h                     //false = 08:14 PM style, true = 20:14
    readonly property string sceneName: LockSettings.scene
    property bool sceneActive: false

    readonly property string transitionStyle: LockSettings.transition     //"dissolve" or "shutter"
    property string shotAscii: ""
    readonly property string forgePath: (Quickshell.env("HOME") || "") + "/.local/bin/ascii-forge"

    property bool engaging: false
    property bool shotOk: false
    property string shotPath: ""
    property double shotStartedAt: 0
    property int transitionSeq: 0
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000"

    readonly property string scenesDir: (Quickshell.env("HOME") || "") + "/.config/quickshell/lockscenes"
    readonly property bool sceneIsAscii: sceneName.indexOf("ascii:") === 0
    readonly property string sceneSource: sceneIsAscii ? "scenes/AsciiPlayer.qml" : ("scenes/" + sceneName + ".qml")
    readonly property string sceneFile: sceneIsAscii ? (scenesDir + "/" + sceneName.slice(6) + ".asc") : ""

    property bool unlocking: false
    property int unlockSeq: 0

    SystemClock {
        id: clockSrc
        precision: SystemClock.Seconds
    }

    //--- Escalating lockout (persisted in $XDG_RUNTIME_DIR so restarting Quickshell can't reset it)
    property int failCount: 0
    property double lockoutUntil: 0        //epoch ms
    property int lockoutLeft: 0            //seconds remaining
    readonly property string statePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/rice-lock-state"
    readonly property string shownStatus: lockoutLeft > 0 ? ("LOCKED OUT  " + formatLeft(lockoutLeft)) : status

    function formatLeft(s) {
        var m = Math.floor(s / 60)
        var r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    function shortDelay(s) {
        if (s <= 0) return "NONE"
        if (s < 60) return s + "s"
        return Math.floor(s / 60) + "m"
    }

    //First 2 wrong attempts are free; from the 3rd: 5s, 10s, 10s, 30s, 1m, 5m, then 10m
    function delayFor(n) {
        if (n < 3) return 0
        var t = [5, 10, 30, 60, 300, 600]
        return t[Math.min(n - 3, t.length - 1)]
    }

    function updateLockout() {
        root.lockoutLeft = Math.max(0, Math.ceil((root.lockoutUntil - Date.now()) / 1000))
    }

    function saveState() {
        writeProc.running = false
        writeProc.command = ["sh", "-c", "printf '%s %s' \"$1\" \"$2\" > \"$3\"", "sh", String(root.failCount), String(Math.floor(root.lockoutUntil)), root.statePath]
        writeProc.running = true
    }

    function engageLock() {
        if (sessionLock.locked || root.engaging) return
        root.engaging = true
        root.shotOk = false
        root.shotPath = root.runtimeDir + "/rice-lock-shot-" + Date.now() + ".png"
        root.shotStartedAt = Date.now()
        shotProc.running = false
        shotProc.command = ["sh", "-c", "rm -f \"$1\"/rice-lock-shot-*.png; exec grim -l 0 \"$2\"", "sh", root.runtimeDir, root.shotPath]
        shotProc.running = true
    }

    function beginLock() {
        root.engaging = false
        if (sessionLock.locked) return
        root.failed = false
        root.verifying = false
        root.status = "ENTER PASSWORD"
        root.updateLockout()
        root.lockedAt = Qt.formatTime(new Date(), root.use24h ? "HH:mm" : "hh:mm AP")
        root.lockSeq += 1
        root.sceneActive = true
        sessionLock.locked = true
        root.transitionSeq += 1
        tickTimer.start()
        pamStartTimer.restart()
    }

    function beginUnlock() {
        if (root.unlocking) return
        root.unlocking = true
        root.failed = false
        root.status = "ACCESS GRANTED"
        retryTimer.stop()
        pamStartTimer.stop()
        verifyTimer.stop()
        unlockSafety.restart()
        unlockFxTimer.restart()
    }

    function finishUnlock() {
        root.unlocking = false
        unlockFxTimer.stop()
        unlockSafety.stop()
        root.sceneActive = false
        retryTimer.stop()
        pamStartTimer.stop()
        verifyTimer.stop()
        tickTimer.stop()
        if (pam.active) pam.abort()
        sessionLock.locked = false
        postUnlock.restart()
    }

    function setScene(name) {
        LockSettings.set("scene", name)
    }

    Component.onCompleted: {
        readProc.running = true
    }

    Process { id: writeProc }

    Process {
        id: readProc
        command: ["cat", root.statePath]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim().split(" ")
                if (p.length === 2) {
                    root.failCount = parseInt(p[0]) || 0
                    root.lockoutUntil = parseFloat(p[1]) || 0
                    root.updateLockout()
                }
            }
        }
    }

    Process {
        id: shotProc
        onExited: (code, status) => {
            console.log("grim exit:", code, "after", Date.now() - root.shotStartedAt, "ms")
            root.shotOk = (code === 0)
            root.shotAscii = ""
            if (root.shotOk && root.transitionStyle === "dissolve") {
                asciiProc.running = false
                asciiProc.command = [root.forgePath, "shot", root.shotPath, "--gamma", String(LockSettings.asciiGamma)]
                asciiProc.running = true
            }
            root.beginLock()
        }
    }

    Process { id: cleanupProc }

    Process {
        id: asciiProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.shotAscii = text
                console.log("ascii shot ready:", text.length, "chars after", Date.now() - root.shotStartedAt, "ms")
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) console.log("ascii-forge shot said:", text.trim())
        }
    }

    //--- DEV ONLY: remove the unlock/resetfails once the lock is trusted
    IpcHandler {
        target: "lock"

        function engage(): void { root.engageLock() }
        function resetfails(): void {
            root.failCount = 0
            root.lockoutUntil = 0
            root.updateLockout()
            root.saveState()
        }
        function state(): string {
            return (sessionLock.locked ? ("locked, secure=" + sessionLock.secure) : "unlocked") + ", fails=" + root.failCount + ", lockoutLeft=" + root.lockoutLeft
        }
        function scene(name: string): void { root.setScene(name) }
        function transition(style: string): void { LockSettings.set("transition", style) }
        function setting(key: string, value: string): void { LockSettings.set(key, value) }
        function settings(): string { return LockSettings.dump() }
    }

    Timer {
        id: tickTimer
        interval: 250
        repeat: true
        onTriggered: root.updateLockout()
    }

    Timer {
        id: pamStartTimer
        interval: 150
        onTriggered: {
            var ok = pam.start()
            console.log("PAM start:", ok)
        }
    }

    //Only show VERIFYING if PAM takes noticeably long
    Timer {
        id: verifyTimer
        interval: 400
        onTriggered: if (root.verifying) root.status = "VERIFYING..."
    }

    PamContext {
        id: pam
        config: "rice-lock"     // /etc/pam.d/rice-lock = pam_unix nodelay, no faillock (UI does the backoff)

        onPamMessage: {
            console.log("PAM message:", pam.message, "isError:", pam.messageIsError, "respReq:", pam.responseRequired)
            if (pam.messageIsError) root.status = pam.message
        }
        
        onError: (err) => console.log("PAM error:", err)

        onCompleted: (result) => {
            root.verifying = false
            verifyTimer.stop()
            console.log("PAM completed:", result)
            if (result === PamResult.Success) {
                root.failCount = 0
                root.lockoutUntil = 0
                root.lockoutLeft = 0
                root.saveState()
                root.beginUnlock()
            } else {
                root.failCount += 1
                var d = root.delayFor(root.failCount)
                if (d > 0) root.lockoutUntil = Date.now() + d * 1000
                root.updateLockout()
                root.saveState()
                console.log("fails:", root.failCount, "delay:", d)
                root.failed = true
                root.status = "DENIED"
                retryTimer.restart()
            }
        }
    }

    Timer {
        id: retryTimer
        interval: 600
        onTriggered: {
            root.failed = false
            root.status = "ENTER PASSWORD"
            var ok = pam.start()
            console.log("PAM restart:", ok)
        }
    }

    //Short green "ACCESS GRANTED" flash, then the reverse dissolve (or a plain unlock when no ASCII shot exists)
    Timer {
        id: unlockFxTimer
        interval: 280
        onTriggered: {
            if (root.shotOk && root.shotAscii !== "") root.unlockSeq += 1
            else root.finishUnlock()
        }
    }

    //Safety: never stay locked after a correct password, whatever the animation does
    Timer {
        id: unlockSafety
        interval: 2600
        onTriggered: root.finishUnlock()
    }

    //Clean up the screenshot shortly AFTER the lock is released, so it can't flicker away early
    Timer {
        id: postUnlock
        interval: 400
        onTriggered: {
            if (sessionLock.locked || root.engaging) return
            root.shotOk = false
            root.shotAscii = ""
            cleanupProc.running = false
            cleanupProc.command = ["sh", "-c", "rm -f \"$1\"/rice-lock-shot-*.png", "sh", root.runtimeDir]
            cleanupProc.running = true
        }
    }

    WlSessionLock {
        id: sessionLock

        onLockedChanged: console.log("lockedChanged:", locked)
        onSecureChanged: console.log("secureChanged:", secure)

        WlSessionLockSurface {
            id: surface
            color: "#0a0a0a"

            Item {
                id: lockRoot
                anchors.fill: parent
                focus: true

                Loader {
                    id: sceneLoader
                    anchors.fill: parent
                    source: root.sceneSource
                    onLoaded: {
                        item.active = Qt.binding(function() { return root.sceneActive })
                        if (root.sceneIsAscii) item.file = Qt.binding(function() { return root.sceneFile })
                        item.accent = Qt.binding(function() { return LockSettings.colors.scene })
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: sceneLoader.status === Loader.Error
                    source: "scenes/AsciiField.qml"
                    onLoaded: item.active = Qt.binding(function() { return root.sceneActive })
                }

                Timer {
                    interval: 300
                    running: true
                    repeat: false
                    onTriggered: pw.forceActiveFocus()
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: pw.forceActiveFocus()
                    cursorShape: Qt.BlankCursor
                }

                //Hidden input that receives the keystrokes
                TextInput {
                    id: pw
                    width: 1
                    height: 1
                    opacity: 0
                    focus: true
                    echoMode: TextInput.Password
                    enabled: !root.failed

                    Component.onCompleted: forceActiveFocus()

                    //Ignore typing while locked out
                    onTextChanged: {
                        if (text.length > 0) root.keyActivity += 1
                        if ((root.lockoutLeft > 0 || root.unlocking) && text.length > 0) text = ""
                    }

                    onAccepted: {
                        if (root.unlocking) return
                        if (root.verifying) return
                        if (root.lockoutLeft > 0) { pw.text = ""; return }
                        if (pam.responseRequired) {
                            root.verifying = true
                            verifyTimer.restart()
                            pam.respond(pw.text)
                        }
                        pw.text = ""
                    }
                    Keys.onEscapePressed: pw.text = ""
                }

                Connections {
                    target: root
                    function onLockSeqChanged() {
                        if (root.shotOk && root.transitionStyle === "dissolve") return
                        clockText.replay(true)
                        dateText.replay(true)
                    }
                }

                //--- CLOCK + DATE BLOCK
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -90
                    spacing: 12

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: clockText.width + (root.use24h ? 0 : 16 + ampmText.width)
                        height: clockText.height

                        DecodeText {
                            id: clockText
                            target: root.use24h ? Qt.formatTime(clockSrc.date, "HH:mm") : Qt.formatTime(clockSrc.date, "hh:mm AP").slice(0, 5)
                            color: "#e8e8f0"
                            font.pixelSize: 170
                            font.weight: Font.Light
                        }
                        DecodeText {
                            id: ampmText
                            visible: !root.use24h
                            target: Qt.formatTime(clockSrc.date, "AP")
                            animate: false
                            charset: "AP"
                            color: "#9a9aad"
                            font.pixelSize: 34
                            anchors.left: clockText.right
                            anchors.leftMargin: 16
                            anchors.baseline: clockText.baseline
                        }
                    }

                    DecodeText {
                        id: dateText
                        anchors.horizontalCenter: parent.horizontalCenter
                        target: Qt.formatDate(clockSrc.date, "dddd · d MMM yyyy").toUpperCase()
                        charset: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
                        stagger: 35
                        color: "#9a9aad"
                        font.pixelSize: 24
                        font.letterSpacing: 6
                    }

                    //HUD divider with end ticks
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 440
                        height: 9
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: "#2a2a35" }
                        Rectangle { x: 0; width: 1; height: 9; color: "#5a5a6a" }
                        Rectangle { x: parent.width - 1; width: 1; height: 9; color: "#5a5a6a" }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "LOCKED SINCE  " + root.lockedAt
                        color: "#5a5a6a"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 13
                        font.letterSpacing: 3
                    }
                }

                //--- PASSWORD FIELD + STATUS
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 170
                    spacing: 18

                    LockField {
                        anchors.horizontalCenter: parent.horizontalCenter
                        typedLen: pw.text.length
                        failed: root.failed
                        verifying: root.verifying
                        lockedOut: root.lockoutLeft > 0
                        activity: root.keyActivity
                        granted: root.unlocking
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.shownStatus
                        color: root.unlocking ? "#55ff99" : ((root.failed || root.lockoutLeft > 0) ? "#ff5555" : "#9a9aad")
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 16
                        font.letterSpacing: 3
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10
                        visible: root.failCount > 0

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "FAILED"
                            color: "#7a7a8c"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 12
                            font.letterSpacing: 3
                        }
                        Repeater {
                            model: 3
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10
                                height: 10
                                color: index < root.failCount ? "#ff5555" : "transparent"
                                border.width: 1
                                border.color: index < root.failCount ? "#ff5555" : "#3a3a48"
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.failCount > 3
                            text: "+" + (root.failCount - 3)
                            color: "#ff5555"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 12
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.failCount >= 2
                            text: "·  NEXT WRONG: " + root.shortDelay(root.delayFor(root.failCount + 1))
                            color: "#7a7a8c"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 12
                            font.letterSpacing: 2
                        }
                    }
                }

                LockShutter {
                    id: shutter
                    anchors.fill: parent
                    source: (root.shotOk && root.transitionStyle === "shutter") ? ("file://" + root.shotPath) : ""
                    Component.onCompleted: if (source !== "") play()

                    Connections {
                        target: root
                        function onTransitionSeqChanged() { if (root.shotOk && root.transitionStyle === "shutter") shutter.play() }
                    }
                }

                LockDissolve {
                    id: dissolve
                    anchors.fill: parent
                    source: (root.shotOk && root.transitionStyle === "dissolve") ? ("file://" + root.shotPath) : ""
                    asciiText: root.shotAscii
                    ghostColor: LockSettings.colors.ghost
                    beamColor: LockSettings.colors.beam
                    onRevealed: {
                        clockText.replay(true)
                        dateText.replay(true)
                    }
                    onFinished: root.finishUnlock()
                    Component.onCompleted: if (source !== "") play()

                    Connections {
                        target: root
                        function onTransitionSeqChanged() { if (root.shotOk && root.transitionStyle === "dissolve") dissolve.play() }
                    }
                    Connections {
                        target: root
                        function onUnlockSeqChanged() { dissolve.playReverse() }
                    }
                }
            }
        }
    }
}