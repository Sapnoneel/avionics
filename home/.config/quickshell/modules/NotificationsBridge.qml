pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: root

    //--- PERSISTENCE (history + DND survive restarts) -------------------------------------------------------
    readonly property string statePath: Quickshell.env("HOME") + "/.config/rice/notifications.json"
    property bool saveEnabled: false
    property bool restoredOnce: false

    function dayKeyOf(ms) {
        var d = new Date(ms)
        return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate()
    }

    //fills the history from the saved file; restored rows get negative ids so they never collide with live ones
    function restore(raw) {
        if (restoredOnce) return
        restoredOnce = true
        try {
            if (raw && raw.trim() !== "") {
                var data = JSON.parse(raw)
                if (data.dnd === true) root.dnd = true
                var h = data.history || []
                for (var i = 0; i < h.length; i++) {
                    var e = h[i]
                    var img = e.image || ""
                    if (img.indexOf("image://qsimage") === 0) img = ""            //in-memory images do not survive a restart
                    historyModel.append ({
                        notifId: -(i + 1),
                        appName: e.appName || "",
                        summary: e.summary || "",
                        body: e.body || "",
                        image: img,
                        urgency: e.urgency !== undefined ? e.urgency : 1,
                        receivedAt: e.receivedAt || 0,
                        desktopEntry: e.desktopEntry || "",
                        actionsJson: "[]",
                        expanded: false,
                        restored: true,
                        dayKey: root.dayKeyOf(e.receivedAt || 0)
                    })
                }
            }
        } catch (err) {
            console.log("Notifications: bad state file", err)
        }
        root.saveEnabled = true
    }

    function writeState() {
        var arr = []
        var n = Math.min(historyModel.count, 60)
        for (var i = 0; i < n; i++) {
            var m = historyModel.get(i)
            arr.push({
                appName: m.appName,
                summary: m.summary,
                body: m.body.slice(0, 500),
                image: m.image,
                urgency: m.urgency,
                receivedAt: m.receivedAt,
                desktopEntry: m.desktopEntry
            })
        }
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" > \"$2\"", "sh", JSON.stringify({ dnd: root.dnd, history: arr }), root.statePath])
    }

    function scheduleSave() {
        if (saveEnabled) saveTimer.restart()
    }

    onDndChanged: scheduleSave()

    FileView {
        path: root.statePath
        onLoaded: root.restore(text())
    }
    //no state file yet (first run): allow saving anyway
    Timer {
        interval: 2000
        running: true
        onTriggered: root.saveEnabled = true
    }
    Timer {
        id: saveTimer
        interval: 500
        onTriggered: root.writeState()
    }

    //Raw server - capabilities explicit per what verified live
    NotificationServer {
        id: server
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        actionIconsSupported: true
        bodySupported: true

        onNotification: (notif) => {
            notif.tracked = true
            
            var actionsArr = []
            for (var i = 0; i < notif.actions.length; i++) {
                actionsArr.push({ identifier: notif.actions[i].identifier, text: notif.actions[i].text })
            }

            var actionsText = JSON.stringify(actionsArr)
            var now = Date.now()

            notifModel.append({
                notifId: notif.id,
                appName: notif.appName,
                summary: notif.summary,
                body: notif.body,
                image: notif.image,
                urgency: notif.urgency,
                receivedAt: now,
                expireTimeout: notif.expireTimeout,
                actionsJson: actionsText,
                screenVisible: !root.dnd || notif.urgency === NotificationUrgency.Critical,
                expanded: false
            })
            historyModel.insert(0, {
                notifId: notif.id,
                appName: notif.appName,
                summary: notif.summary,
                body: notif.body,
                image: notif.image,
                urgency: notif.urgency,
                receivedAt: now,
                actionsJson: actionsText,
                expanded: false,
                restored: false,
                dayKey: root.dayKeyOf(now)
            })
            root.lastReceivedId = notif.id
            root.scheduleSave()
        }
    }

    Process {
        id: launcher
        command: ["true"]
        onExited: command = ["true"]
    }

    Process {
        id: clientsQuery
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var clients = JSON.parse(this.text)
                    var match = null
                    for (var i = 0; i < clients.length; i++) {
                        var c = clients[i]
                        if (c.class === root.pendingMatchEntry) {
                            match = c
                            if (root.pendingMatchHint && c.title.indexOf(root.pendingMatchHint) !== -1) {
                                break
                            }
                        }
                    }
                    if (match) {
                        wsSwitch.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ workspace = \"" + match.workspace.id + "\" }))"]
                        wsSwitch.running = true
                    } else {
                        console.log("No client window found matching:", root.pendingMatchEntry)
                    }
                } catch (e) {
                    console.log("Failed to parse hyprctl clients output:", e)
                }
            }
        }
    }

    Process {
        id: wsSwitch
        command: ["true"]
    }

    property string pendingMatchEntry: ""
    property string pendingMatchHint: ""

    function openNotification(id) {
        var vals = server.trackedNotifications.values
        var found = false
        for (var i = 0; i < vals.length; i++) {
            if (vals[i].id === id) {
                found = true
                var n = vals[i]
                var hasDefault = false
                for (var j = 0; j < n.actions.length; j++) {
                    if (n.actions[j].identifier === "default") {
                        var savedEntry = n.desktopEntry
                        var savedSummary = n.summary
                        n.actions[j].invoke()
                        hasDefault = true
                        attemptWorkspaceJump(savedEntry, savedSummary)
                        break
                    }
                }
                if (!hasDefault && n.desktopEntry && n.desktopEntry.length > 0) {
                    launcher.command = ["gtk-launch", n.desktopEntry]
                    launcher.running = true
                } else {
                    // nothing to launch
                }
                break
            }
        }
        if (!found) {
            //restored history rows have no live notification: launch the app instead
            for (var h = 0; h < historyModel.count; h++) {
                var e = historyModel.get(h)
                if (e.notifId === id && e.desktopEntry && e.desktopEntry.length > 0) {
                    launcher.command = ["gtk-launch", e.desktopEntry]
                    launcher.running = true
                    break
                }
            }
        }
    }

    function attemptWorkspaceJump(desktopEntry, hint) {
        if (!desktopEntry || desktopEntry.length === 0) return
        root.pendingMatchEntry = desktopEntry
        root.pendingMatchHint = hint
        clientsQuery.running = true
    }

    //Exposed to rest of the shell
    readonly property alias trackedNotifications: server.trackedNotifications

    //Proper ListModel - Repeater diffs this correctly, no null-modelData flicker
    ListModel {
        id: notifModel
    }
    readonly property alias notifModel: notifModel

    //newest-first copy used by the notification center
    ListModel { id: historyModel }
    readonly property alias historyModel: historyModel

    //do-not-disturb: new toasts are silenced (critical ones still show), history keeps everything
    property bool dnd: false

    //Watched by NotificationTrayIcon to trigger the glitch-flash on arrival
    property int lastReceivedId: -1

    signal notificationDismissed(int id)

    function dismiss(id) {
        for (var i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).notifId === id) {
                notifModel.remove(i)
                break
            }
        }
        for (var h = 0; h < historyModel.count; h++) {
            if (historyModel.get(h).notifId === id) {
                historyModel.remove(h)
                break
            }
        }
        var vals = server.trackedNotifications.values
        //Tells the sender's side it was dismissed too, if it's still tracked
        for (var j = 0; j < vals.length; j++) {
            if (vals[j].id === id) {
                vals[j].dismiss()
                break
            }
        }
        root.scheduleSave()
        root.notificationDismissed(id)
    }

    function clearAll() {
        var ids = []
        for (var i = 0; i < notifModel.count; i++) ids.push(notifModel.get(i).notifId)
        var vals = server.trackedNotifications.values.slice()
        for (var j = 0; j < vals.length; j++) vals[j].dismiss()
        notifModel.clear()
        historyModel.clear()
        for (var k = 0; k < ids.length; k++) root.notificationDismissed(ids[k])
        root.scheduleSave()
    }

    function setHistoryExpanded(id, expanded) {
        for (var i = 0; i < historyModel.count; i++) {
            if (historyModel.get(i).notifId === id) {
                historyModel.setProperty(i, "expanded", expanded)
                break
            }
        }
    }

    function closeHistory() { historyVisible = false }

    function invokeAction(id, actionIdentifier) {
        var vals = server.trackedNotifications.values
        for (var i = 0; i < vals.length; i++) {
            if (vals[i].id === id) {
                var savedEntry = vals[i].desktopEntry
                var savedSummary = vals[i].summary
                for (var j = 0; j < vals[i].actions.length; j++) {
                    if (vals[i].actions[j].identifier === actionIdentifier) {
                        vals[i].actions[j].invoke()
                        attemptWorkspaceJump(savedEntry, savedSummary)
                        break
                    }
                }
                break
            }
        }
    }

    function setScreenVisible(id, visible) {
        for (var i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).notifId === id) {
                notifModel.setProperty(i, "screenVisible", visible)
                break
            }
        }
    }

    function setExpanded(id, expanded) {
        for (var i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).notifId === id) {
                notifModel.setProperty(i, "expanded", expanded)
                break
            }
        }
    }

    property bool hasUnread: notifModel.count > 0
    property bool hasUrgent: {
        for (var i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).urgency === NotificationUrgency.Critical) return true
        }
        return false
    }

    property bool historyVisible: false
    function toggleHistory() { historyVisible = !historyVisible }
}