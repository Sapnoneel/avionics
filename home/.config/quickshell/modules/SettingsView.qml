import QtQuick

//--- SETTINGS VIEW --------------------------------------------------------------------
//Alert settings with test buttons
//Values live in settings.json (time-settings.sh); time_alert.py reads them on every alert, so changes apply at once
Item {
    id: root

    readonly property var s: TimeBridge.settings
    readonly property string soundDir: "/usr/share/sounds/freedesktop/stereo/"
    readonly property var alarmSounds: ["alarm-clock-elapsed", "bell", "phone-incoming-call", "dialog-warning", "message-new-instant"]
    readonly property var chimeSounds: ["complete", "message", "message-new-instant", "bell", "dialog-information", "service-login"]

    //values as edited in the UI (saved after a short pause)
    property int sSnooze: 5
    property int sRing: 60
    property bool sSound: true
    property int aIdx: 0
    property int nIdx: 0
    property bool aDirty: false
    property bool nDirty: false
    property string testKind: ""

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
    function nameOf(list, i) { return list[i].replace(/-/g, " ").toUpperCase(); }
    function pathOf(list, i) { return soundDir + list[i] + ".oga"; }

    function indexOfPath(list, path) {
        const base = (path || "").replace(soundDir, "").replace(".oga", "");
        const i = list.indexOf(base);
        return i >= 0 ? i : 0;
    }

    function sync() {
        if (applyTimer.running) return;              //don't overwrite what's being edited
        if (s.snooze_min === undefined) return;
        sSnooze = s.snooze_min;
        sRing = s.sound_max_s;
        sSound = s.sound_enabled === true;
        aIdx = indexOfPath(alarmSounds, s.sound_file);
        nIdx = indexOfPath(chimeSounds, s.notice_file);
        aDirty = false;
        nDirty = false;
    }

    onSChanged: sync()

    function apply() {
        if (sSnooze !== s.snooze_min) TimeBridge.settingSet("snooze_min", sSnooze);
        if (sRing !== s.sound_max_s) TimeBridge.settingSet("sound_max_s", sRing);
        if (sSound !== (s.sound_enabled === true)) TimeBridge.settingSet("sound_enabled", sSound ? "on" : "off");
        if (aDirty) TimeBridge.settingSet("sound_file", pathOf(alarmSounds, aIdx));
        if (nDirty) TimeBridge.settingSet("notice_file", pathOf(chimeSounds, nIdx));
    }

    function bump(key, d) {
        if (key === "snooze") sSnooze = clamp(sSnooze + d, 1 , 30);
        else sRing = clamp(sRing + d, 15, 300);
        applyTimer.restart();
    }

    function cycle(which, d) {
        if (which === "alarm") {
            aIdx = (aIdx + d + alarmSounds.length) % alarmSounds.length;
            aDirty = true;
        } else {
            nIdx = (nIdx + d + chimeSounds.length) % chimeSounds.length;
            nDirty = true;
        }
        applyTimer.restart();
    }

    //save pending changes first, then fire the real alert
    function test(kind) {
        applyTimer.stop();
        apply();
        testKind = kind;
        testTimer.restart();
    }

    onVisibleChanged: {
        if (visible) TimeBridge.refreshSettings();
    }

    Timer {
        id: applyTimer
        interval: 600
        onTriggered: root.apply()
    }

    Timer {
        id: testTimer
        interval: 700
        onTriggered: TimeBridge.runAlertTest(root.testKind)
    }

    //--- small building blocks
    component Btn: HudButton {
        height: 34
        fontSize: 11
        letterSpacing: 2
    }

    component Stepper: PanelStepper {}

    //--- layout
    Column {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        Text {
            text: "ALERT SETTINGS"
            color: Theme.textMain
            font.family: "monospace"
            font.pixelSize: 15
            font.weight: Font.Bold
            font.letterSpacing: 2
        }

        Row {
            spacing: 10
            Stepper {
                width: (root.width - 10) / 2
                label: "SNOOZE (MIN)"
                valueText: root.sSnooze
                onMinus:root.bump("snooze", -1)
                onPlus: root.bump("snooze", 1)
            }
            Stepper {
                width: (root.width - 10) / 2
                label: "ALARM RINGS FOR (SEC)"
                valueText: root.sRing
                onMinus: root.bump("ring", -15)
                onPlus: root.bump("ring", 15)
            }
        }

        Item {
            width: parent.width
            height: 50

            Text {
                text: "ALERT SOUNDS"
                color: Theme.textMuted
                font.family: "monospace"
                font.pixelSize: 10
                font.letterSpacing: 1
            }
            Rectangle {
                y: 16
                width: parent.width
                height: 32
                color: root.sSound ? Theme.textMain : (soundMouse.containsMouse ? Theme.surface : "transparent")
                border.color: root.sSound ? Theme.textMain : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: root.sSound ? "ON" : "OFF"
                    color: root.sSound ? Theme.barBg : Theme.textMain
                    font.family: "monospace"
                    font.pixelSize: 12
                    font.letterSpacing: 2
                }
                MouseArea {
                    id: soundMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.sSound = !root.sSound;
                        applyTimer.restart();
                    }
                }
            }
        }

        Stepper {
            width: parent.width
            label: "ALARM SOUND"
            valueText: root.nameOf(root.alarmSounds, root.aIdx)
            minusText: "<"
            plusText: ">"
            onMinus: root.cycle("alarm", -1)
            onPlus: root.cycle("alarm", 1)
        }

        Stepper {
            width: parent.width
            label: "CHIME SOUND  (POMODORO PHASE CHANGES)"
            valueText: root.nameOf(root.chimeSounds, root.nIdx)
            minusText: "<"
            plusText: ">"
            onMinus: root.cycle("chime", -1)
            onPlus: root.cycle("chime", 1)
        }

        Row {
            spacing: 10
            Btn {
                width: (root.width - 10) / 2
                label: "TEST ALARM"
                onClicked: root.test("alarm")
            }
            Btn {
                width: (root.width - 10) / 2
                label: "TEST CHIME"
                onClicked: root.test("notice")
            }
        }

        Text {
            width: parent.width
            text: "Applies to alarms, timers, reminders and pomodoro alerts. Pomodoro lengths are in TOOLS > POMODORO. The alert notification itself stays until you act"
            color: Theme.dim
            wrapMode: Text.Wrap
            font.family: "monospace"
            font.pixelSize: 9
            font.letterSpacing: 1
        }
    }
}