import QtQuick

//Linux-Rice SDDM login theme
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: root.cBg

    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    property var userNames: []
    property int userIndex: 0
    property string userName: userNames.length > 0 ? userNames[userIndex] : userModel.lastUser
    readonly property bool devKeys: String(config.devKeys) === "true"
    property string status: "ENTER PASSWORD"
    property bool failed: false
    property bool verifying: false
    property bool granted: false
    property int keyActivity: 0
    property date now: new Date()
    property var sessionNames: []
    property int sessionIndex: 0
    readonly property bool forcePower: String(config.forcePower) === "true"
    readonly property bool debugInfo: String(config.debug) === "true"
    function cfgColor(v, d) { var s = String(v); return /^#[0-9a-fA-F]{6,8}$/.test(s) ? s : d }
    readonly property color cScene: cfgColor(config.sceneColor, "#2f6f8f")
    readonly property color cBg: cfgColor(config.bgColor, "#0a0a0a")
    readonly property color cText: cfgColor(config.textColor, "#e8e8f0")
    readonly property color cMuted: cfgColor(config.mutedColor, "#9a9aad")
    readonly property color cDim: cfgColor(config.dimColor, "#6a6a7c")
    readonly property color cLine: cfgColor(config.lineColor, "#2a2a35")
    readonly property color cPlate: cfgColor(config.plateColor, "#e60a0a0a")

    Component.onCompleted: {
        root.sessionIndex = Math.max(0, sessionModel.lastIndex)
        console.log("rice-sddm user:", root.userName, "session index:", root.sessionIndex)
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        id: retryTimer
        interval: 700
        onTriggered: {
            root.failed = false
            root.status = "ENTER PASSWORD"
        }
    }

    //If SDDM never answers, don't stay on VERIFYING forever
    Timer {
        id: noReplyTimer
        interval: 15000
        onTriggered: {
            if (!root.verifying) return
            root.verifying = false
            root.status = "NO RESPONSE"
            retryTimer.restart()
        }
    }

    //Collects the user names from SDDM's user model (the last used user is preselected)
    Repeater {
        model: userModel
        delegate: Item {
            Component.onCompleted: {
                var n = root.userNames.slice()
                n[index] = model.name
                root.userNames = n
                if (model.name === userModel.lastUser) root.userIndex = index
            }
        }
    }

    Repeater {
        model: sessionModel
        delegate: Item {
            Component.onCompleted: {
                var n = root.sessionNames.slice()
                n[index] = model.name
                root.sessionNames = n
            }
        }
    }

    function handleFail() {
        noReplyTimer.stop()
        root.verifying = false
        root.failed = true
        root.status = "DENIED"
        retryTimer.restart()
    }

    function handleSuccess() {
        noReplyTimer.stop()
        root.verifying = false
        root.granted = true
        root.status = "ACCESS GRANTED"
    }

    function nextUser(d) {
        if (userNames.length > 1) userIndex = (userIndex + d + userNames.length) % userNames.length
    }

    function nextSession(d) {
        if (sessionNames.length > 1) sessionIndex = (sessionIndex + d + sessionNames.length) % sessionNames.length
    }

    Connections {
        target: sddm
        function onLoginFailed() { root.handleFail() }
        function onLoginSucceeded() { root.handleSuccess() }
    }

    AsciiField {
        anchors.fill: parent
        accent: root.cScene
    }

    MouseArea {
        anchors.fill: parent
        onClicked: pw.forceActiveFocus()
    }

    //Hidden input that receives the keystrokes
    TextInput {
        id: pw
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        enabled: !root.failed && !root.granted

        Component.onCompleted: forceActiveFocus()
        onTextChanged: if (text.length > 0) root.keyActivity += 1

        onAccepted: {
            if (root.verifying || root.granted) return
            root.verifying = true
            root.status = "VERIFYING..."
            noReplyTimer.restart()
            sddm.login(root.userName, pw.text, root.sessionIndex)
            pw.text = ""
        }
        Keys.onEscapePressed: pw.text = ""
        Keys.onPressed: (event) => {
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_Left) { root.nextUser(-1); event.accepted = true }
                else if (event.key === Qt.Key_Right) { root.nextUser(1); event.accepted = true }
                else if (event.key === Qt.Key_Up) { root.nextSession(-1); event.accepted = true }
                else if (event.key === Qt.Key_Down) { root.nextSession(1); event.accepted = true }
            }
            if (!root.devKeys) return
            if (event.key === Qt.Key_F1) { root.handleFail(); event.accepted = true }
            else if (event.key === Qt.Key_F2) { root.handleSuccess(); event.accepted = true }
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
            width: clockText.width + 16 + ampmText.width
            height: clockText.height

            DecodeText {
                id: clockText
                target: Qt.formatTime(root.now, "hh:mm AP").slice(0, 5)
                color: root.cText
                font.pixelSize: 170
                font.weight: Font.Light
            }
            DecodeText {
                id: ampmText
                target: Qt.formatTime(root.now, "AP")
                animate: false
                charset: "AP"
                color: root.cMuted
                font.pixelSize: 34
                anchors.left: clockText.right
                anchors.leftMargin: 16
                anchors.baseline: clockText.baseline
            }
        }

        DecodeText {
            anchors.horizontalCenter: parent.horizontalCenter
            target: Qt.formatDate(root.now, "dddd · d MMM yyyy").toUpperCase()
            charset: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
            stagger: 35
            color: root.cMuted
            font.pixelSize: 24
            font.letterSpacing: 6
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 440
            height: 9
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: root.cLine }
            Rectangle { x: 0; width: 1; height: 9; color: root.cDim }
            Rectangle { x: parent.width - 1; width: 1; height: 9; color: root.cDim }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "LOGIN AS  " + root.userName.toUpperCase() + (root.userNames.length > 1 ? "   ·   CTRL+← →" : "")
            color: root.cDim
            font.family: root.mono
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
            lockedOut: false
            granted: root.granted
            activity: root.keyActivity
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.status
            color: root.granted ? "#55ff99" : (root.failed ? "#ff5555" : root.cMuted)
            font.family: root.mono
            font.pixelSize: 16
            font.letterSpacing: 3
        }
    }

    //--- SESSION (bottom left)
    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 40
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        width: sessionRow.width + 28
        height: 40
        color: root.cPlate
        border.width: 1
        border.color: root.cLine

        Row {
            id: sessionRow
            anchors.centerIn: parent
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "SESSION"
                color: root.cMuted
                font.family: root.mono
                font.pixelSize: 13
                font.letterSpacing: 3
            }
            HudButton {
                label: root.sessionNames.length > 0 ? root.sessionNames[root.sessionIndex].toUpperCase() : "-"
                base: root.cText
                onActivated: root.nextSession(1)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.sessionNames.length > 1
                text: "CTRL+↑ ↓"
                color: root.cDim
                font.family: root.mono
                font.pixelSize: 12
                font.letterSpacing: 2
            }
        }
    }

    //--- POWER (bottom right)
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 40
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        width: powerRow.width + 20
        height: 40
        color: root.cPlate
        border.width: 1
        border.color: root.cLine
        visible: powerRow.width > 0

        Row {
            id: powerRow
            anchors.centerIn: parent
            spacing: 4

            HudButton {
                visible: sddm.canSuspend || root.devKeys || root.forcePower
                label: "SLEEP"
                confirmLabel: "CONFIRM SLEEP"
                onActivated: sddm.suspend()
            }
            HudButton {
                visible: sddm.canReboot || root.devKeys || root.forcePower
                label: "RESTART"
                confirmLabel: "CONFIRM RESTART"
                onActivated: sddm.reboot()
            }
            HudButton {
                visible: sddm.canPowerOff || root.devKeys || root.forcePower
                label: "SHUTDOWN"
                confirmLabel: "CONFIRM SHUTDOWN"
                onActivated: sddm.powerOff()
            }
        }
    }

    Text {
        visible: root.debugInfo
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        color: root.cDim
        font.family: root.mono
        font.pixelSize: 11
        text: "suspend=" + sddm.canSuspend + "  reboot=" + sddm.canReboot + "  poweroff=" + sddm.canPowerOff + "  hibernate=" + sddm.canHibernate
    }
}