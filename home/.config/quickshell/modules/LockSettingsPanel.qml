import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    IpcHandler {
        target: "locksettings"
        function toggle(): void { LockSettingsBridge.toggle() }
        function open(): void { LockSettingsBridge.open = true }
        function close(): void { LockSettingsBridge.close() }
        function lock(): void { LockSettingsBridge.openTab("lock") }
        function power(): void { LockSettingsBridge.openTab("power") }
    }

    PanelWindow {
        id: win
        visible: LockSettingsBridge.open
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        //outside click closes
        MouseArea {
            anchors.fill: parent
            onClicked: LockSettingsBridge.close()
        }

        Item {
            id: body
            width: 460
            height: 600
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            focus: win.visible

            Keys.onEscapePressed: LockSettingsBridge.close()
            Keys.onTabPressed: LockSettingsBridge.tab = (LockSettingsBridge.tab === "lock") ? "power" : "lock"

            //absorber so clicks inside the panel doesn't close it
            MouseArea { anchors.fill: parent }

            NotificationFrame {
                anchors.fill: parent
                baseColor: Theme.barBg
                accentColor: Theme.border
                glowColor: Theme.textMain
            }

            LockTabs {
                id: tabs
                height: 24
                anchors.top: parent.top
                anchors.topMargin: 16
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
            }

            LockSettingsView {
                visible: LockSettingsBridge.tab === "lock"
                anchors.top: tabs.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
            }

            PowerSettingsView {
                visible: LockSettingsBridge.tab === "power"
                anchors.top: tabs.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
            }
        }
    }
}