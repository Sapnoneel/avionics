import QtQuick
import Quickshell
import QtQuick.Shapes
import Quickshell.Services.UPower

//--- BATTERY ----------------------------------------------
//Icon-only, fully transparent - no slash shape, since there's only one state to show here, not multiple slots to distinguish
Item {
    id: root

    property real shear: 7
    width: 22
    height: 20

    readonly property var device: UPower.displayDevice
    readonly property int pct: device.ready ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: device.state === UPowerDeviceState.Charging

    //Tried icon by charge level, using the same Nerd Font glyph set validated in the first prototype
    //Charging always overrides with the bolt glyph
    readonly property string icon: {
        if (root.charging) return "\uf0e7";
        if (root.pct <= 20) return "\uf244";
        if (root.pct <= 40) return "\uf243";
        if (root.pct <= 60) return "\uf242";
        if (root.pct <= 80) return "\uf241";
        return "\uf240"
    }

    Text {
        anchors.centerIn: parent
        text: root.icon             //Nerd Font glyph decided from above battery percentage
        color: (!root.charging && root.pct <= 15) ? Theme.danger : Theme.barBotFg
        font.pixelSize: 14
        font.family: "JetBrainsMono Nerd Font"
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
    }

    BarTooltip {
        target: root
        hovered: mouse.containsMouse
        text: root.pct + "%" + (root.charging ? " - charging" : "")
    }
}