import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "."

PopupWindow {
    id: popup

    //WlrLayershell.namespace: "quickshell:system-expanded"

    implicitWidth: 300
    implicitHeight: 130

    color: "transparent"

    property bool expanded: false
    property real fullWidth: 280
    visible: expanded || revealMask.width > 0

    property real rowH: implicitHeight / 4
    property real slotW: 260 / 3
    property real rightShearTop: 266
    property real rightShearBottom: 280

    property int currentProfileIndex: 1         //PLACEHOLDER - not yet reading `asusctl profile get`
    property int currentGpuIndex: 1             //PLACEHOLDER - not yet reading `supergfxctl -g`
    property int tickCount: 14

    Item {
        id: revealMask
        anchors.top: parent.top
        anchors.left: parent.left
        height: popup.implicitHeight
        width: popup.expanded ? popup.fullWidth : 0
        clip: true

        Behavior on width {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        //Curved connector lines, from the collapsed strip into each row
        Shape {
            anchors.fill: parent
            antialiasing: true
            layer.enabled: true
            layer.samples: 4

            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.wsNumberFg; strokeWidth: 1
                startX: 0; startY: popup.rowH * 0.5 - 4
                PathQuad { x: 20; y: popup.rowH * 0.5; controlX: 10; controlY: popup.rowH * 0.5 - 10 }
            }

            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.wsNumberFg; strokeWidth: 1
                startX: 0; startY: popup.rowH * 1.5 - 4
                PathQuad { x: 20; y: popup.rowH * 1.5; controlX: 10; controlY: popup.rowH * 1.5 - 10 }
            }

            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.wsNumberFg; strokeWidth: 1
                startX: 0; startY: popup.rowH * 2.5 - 4
                PathQuad { x: 20; y: popup.rowH * 2.5; controlX: 10; controlY: popup.rowH * 2.5 - 10 }
            }

            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.wsNumberFg; strokeWidth: 1
                startX: 0; startY: popup.rowH * 3.5 - 4
                PathQuad { x: 20; y: popup.rowH * 3.5; controlX: 10; controlY: popup.rowH * 3.5 - 10 }
            }
        }

        //Row silhouettes - plain parallelograms, single diagonal shear on the right, no notches
        Shape {
            width: popup.fullWidth
            height: popup.implicitHeight
            antialiasing: true
            layer.enabled: true
            layer.samples: 4

            //Row 2: GPU mode - same notch pattern, shifted down one row
            ShapePath {
                fillColor: Qt.rgba(Theme.wsInactiveBg.r, Theme.wsInactiveBg.g, Theme.wsInactiveBg.b, 0.55)
                strokeColor: Theme.wsNumberFg
                strokeWidth: 1.5
                startX: 0; startY: popup.rowH
                PathLine { x: popup.rightShearTop;       y: popup.rowH }
                PathLine { x: popup.rightShearBottom;    y: popup.rowH * 2 }
                PathLine { x: 0;                         y: popup.rowH * 2 }
            }

            //Row 3: Memory Bar - plain taper, no notches
            ShapePath {
                fillColor: Qt.rgba(Theme.wsInactiveBg.r, Theme.wsInactiveBg.g, Theme.wsInactiveBg.b, 0.55)
                strokeColor: Theme.wsNumberFg
                strokeWidth: 1.5
                startX: 0; startY: popup.rowH * 2
                PathLine { x: popup.rightShearTop;    y: popup.rowH * 2 }
                PathLine { x: popup.rightShearBottom; y: popup.rowH * 3 }
                PathLine { x: 0;   y: popup.rowH * 3 }
            }

            //Row 4: Temperature Bar - plain taper, no notches
            ShapePath {
                fillColor: Qt.rgba(Theme.wsInactiveBg.r, Theme.wsInactiveBg.g, Theme.wsInactiveBg.b, 0.55)
                strokeColor: Theme.wsNumberFg
                strokeWidth: 1.5
                startX: 0; startY: popup.rowH * 3
                PathLine { x: popup.rightShearTop;    y: popup.rowH * 3 }
                PathLine { x: popup.rightShearBottom; y: popup.rowH * 4 }
                PathLine { x: 0;   y: popup.rowH * 4 }
            }
        }

        Shape {
            id: profileTrace
            anchors.fill: parent
            antialiasing: true
            layer.enabled: true
            layer.samples: 4

            property real rowBase: popup.rowH - 10
            property real rowTop: 6
            property real plateauStart: 40
            property real plateauEnd: 270
            property real iconSlotW: (plateauEnd - plateauStart) / 3

            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.wsNumberFg; strokeWidth: 1.5
                startX: 0; startY: profileTrace.rowBase
                PathLine { x: 14;                           y: profileTrace.rowBase }
                PathLine { x: 14;                           y: profileTrace.rowBase - 6 }
                PathLine { x: 30;                           y: profileTrace.rowBase - 6 }
                PathLine { x: profileTrace.plateauStart;    y: profileTrace.rowTop }
                PathLine { x: profileTrace.plateauEnd;      y: profileTrace.rowTop }
            }
        }

        //Subtle slot dividers (Profile + GPU rows only)
        Shape {
            anchors.fill: parent
            antialiasing: true
            ShapePath { strokeColor: Theme.wsNumberFg; strokeWidth: 1; fillColor: "transparent"; startX: popup.slotW; startY: popup.rowH + 4; PathLine { x: popup.slotW; y: popup.rowH * 2 - 4 } }
            ShapePath { strokeColor: Theme.wsNumberFg; strokeWidth: 1; fillColor: "transparent"; startX: popup.slotW * 2; startY: popup.rowH + 4; PathLine { x: popup.slotW * 2; y: popup.rowH * 2 - 4 } }
            opacity: 0.4
        }

        //Hatch texture where each connector line enters its row
        Repeater {
            model: 4
            Row {
                required property int index
                x: 6; y: popup.rowH * index + popup.rowH / 2 - 6
                spacing: 3
                Repeater {
                    model: 3
                    Rectangle {
                        width: 2; height: 12
                        color: Theme.wsNumberFg
                        opacity: 0.5
                        rotation: 20
                    }
                }
            }
        }

        //Row 1 content: profile icons
        Repeater {
            model: [Icons.profileSilent, Icons.profileBalanced, Icons.profileTurbo]
            Text {
                required property string modelData
                required property int index
                x: profileTrace.plateauStart + index * profileTrace.iconSlotW
                y: profileTrace.rowTop - 10
                width: profileTrace.iconSlotW
                height: 20
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: modelData; color: Theme.wsNumberFg
                font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"
            }
        }

        Shape {
            id: profileSelector
            antialiasing: true
            property real markerX: profileTrace.plateauStart + popup.currentProfileIndex * profileTrace.iconSlotW + profileTrace.iconSlotW / 2 - markerW / 2
            property real markerW: 16
            property real topY: profileTrace.rowTop - 8
            property real botY: profileTrace.rowTop + 2

            ShapePath {
                fillColor: Theme.wsNumberFg;strokeColor: "transparent"
                startX: profileSelector.markerX; startY: profileSelector.topY
                PathLine { x: profileSelector.markerX + profileSelector.markerW; y: profileSelector }
                PathLine { x: profileSelector.markerX + profileSelector.markerW - 6; y: profileSelector.botY }
                PathLine { x: profileSelector.markerX - 6; y: profileSelector.botY }
            }
            ShapePath {
                strokeColor: "cyan"; strokeWidth: 2; fillColor: "transparent"
                startX: profileSelector.markerX + profileSelector.markerW + 4; startY: profileSelector.topY - 2
                PathLine { x: profileSelector.markerX + profileSelector.markerW + 4; y: profileSelector.botY + 6 }
            }
        }

        //Row 2 content: GPU mode icons
        Row {
            y: popup.rowH; height: popup.rowH; width: 260
            Repeater {
                model: [Icons.gpuEco, Icons.gpuStandard, Icons.gpuPerformance]
                Text {
                    required property string modelData
                    width: popup.slotW; height: popup.rowH
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: modelData; color: Theme.wsNumberFg
                    font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"
                }
            }
        }

        //Select highlighter brackets - profile row

        //Select highlighter brackets - GPU row
        Shape {
            id: gpuHighlight
            antialiasing: true
            property real bxL: popup.currentGpuIndex * popup.slotW + 6
            property real bxR: popup.currentGpuIndex * popup.slotW + popup.slotW - 6
            property real midY: popup.rowH + popup.rowH / 2
            ShapePath {
                strokeColor: Theme.wsNumberFg; strokeWidth: 1.5; fillColor: "transparent"
                startX: gpuHighlight.bxL + 6; startY: gpuHighlight.midY - 8
                PathLine { x: gpuHighlight.bxL; y: gpuHighlight.midY }
                PathLine { x: gpuHighlight.bxL + 6; y: gpuHighlight.midY + 8 }
            }
            ShapePath {
                strokeColor: Theme.wsNumberFg; strokeWidth: 1.5; fillColor: "transparent"
                startX: gpuHighlight.bxR - 6; startY: gpuHighlight.midY - 8
                PathLine { x: gpuHighlight.bxR; y: gpuHighlight.midY }
                PathLine { x: gpuHighlight.bxR - 6; y: gpuHighlight.midY + 8 }
            }
        }

        //Row 3: Memory gauge  - segmented tick meter
        Row {
            x: 24; y: popup.rowH * 2 + popup.rowH / 2 - 5
            spacing: 3
            Repeater {
                model: popup.tickCount
                Rectangle {
                    required property int index
                    width: 12; height: 10; radius: 1
                    color: (index / popup.tickCount * 100) < SystemStats.memPercent ? Theme.wsNumberFg : "transparent"
                    border.color: Theme.wsNumberFg; border.width: 1
                }
            }
        }

        //Row 4: Temperature gauge - segmented tick meter (normalized against 100°C crit)
        Row {
            x: 24; y: popup.rowH * 3 + popup.rowH / 2 - 5
            spacing: 3
            Repeater {
                model: popup.tickCount
                Rectangle {
                    required property int index
                    width: 12; height: 10; radius: 1
                    color: (index / popup.tickCount * 100) < Math.min(SystemStats.tempCelsius, 100) ? Theme.wsNumberFg : "transparent"
                    border.color: Theme.wsNumberFg; border.width: 1
                }
            }
        }
    }
}