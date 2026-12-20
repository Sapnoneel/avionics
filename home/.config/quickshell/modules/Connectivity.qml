import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth

//--- CONNECTIVITY (WiFi + Bluetooth) -----------------------------------------------
//2 stacked icons, transparent, same pattern as Battery - single-state indicators, no slash shape needed
Column {
    spacing: 8

    //--- WiFi --------------------------------
    Item {
        id: wifi
        width: 22; height: 16

        readonly property var wifiDevice: {
            for (let d of Networking.devices.values) {
                if (d.connected) return d;
            }
            return null;
        }
        readonly property bool connected: wifiDevice !== null

        Text {
            anchors.centerIn: parent
            text: wifi.connected ? "\uf1eb" : "\uf1e6"
            color: wifi.connected ? Theme.barBotFg : Theme.barBotDim
            font.pixelSize: 13
            font.family: "JetBrainsMono Nerd Font"
        }

        MouseArea {
            id: wifiMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { wifiTip.hide(); HubBridge.openSection("network") }
        }

        BarTooltip {
            id: wifiTip
            target: wifi
            hovered: wifiMouse.containsMouse
            text: wifi.connected ? "Connected - click to manage" : "Disconnected - click to manage"
        }
    }

    //--- Bluetooth ---------------------------------------------------------
    Item {
        id: bt
        width: 22; height: 16

        readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
        readonly property bool btConnected: {
            if (!Bluetooth.defaultAdapter) return false;
            for (let d of Bluetooth.defaultAdapter.devices.values) {
                if (d.state === BluetoothDeviceState.Connected) return true;
            }
            return false;
        }

        Text {
            anchors.centerIn: parent
            text: "\uf293"
            color: bt.btConnected ? Theme.barBotFg : Theme.barBotDim
            opacity: parent.btEnabled ? 1 : 0.4
            font.pixelSize: 13
            font.family: "JetBrainsMono Nerd Font"
        }

        MouseArea {
            id: btMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { btTip.hide(); HubBridge.openSection("bluetooth") }
        }

        BarTooltip {
            id: btTip
            target: bt
            hovered: btMouse.containsMouse
            text: (bt.btConnected ? "Connected"
                 : bt.btEnabled ? "On, not connected" : "Off") + " - click to manage"
        }
    }
}