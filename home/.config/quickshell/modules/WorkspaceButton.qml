import QtQuick
import QtQuick.Shapes

//--- SINGLE WORKSPACE SLOT ---------------------------
//One consistent fill color for very slot, active or not - per the sketch, the visual distinction is height + number visibility only, never a color swap
Item {
    id: root

    required property var workspace            //the HyprlandWorkspace object
    property bool isActive: workspace.active
    property real shear: 7                     //diagonal drop amount, in px

    width: 22
    height: isActive ? 40 : 20

    Behavior on height {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Shape {
        anchors.fill: parent
        antialiasing: true

        //CurverRenderer gives proper smooth edges on small skewed shapes -
        //default renderer likely causes stray-pixel edge artifacts
        //preferredRendererType: Shape.CurverRenderer
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: Theme.wsInactiveBg
            strokeWidth: -1

            //Inactive: confirmed geometry
            //Active: separate geometry tuned for elongated block
            startX: 0
            startY: root.isActive ? 0 : root.shear

            PathLine {
                x: root.width
                y: root.isActive ? root.shear : (root.height - root.shear)
            }
            PathLine { x: root.width; y: root.height }
            PathLine { x: 0;          y: root.height - root.shear }
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.workspace.id
        color: Theme.wsNumberFg

        //Fades in/out rather than snapping - closer to "getting covered" / "appearing"
        opacity: root.isActive ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 150 }
        }

        font.pixelSize: 12
        font.weight: Font.Medium
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.workspace.activate()
    }
}