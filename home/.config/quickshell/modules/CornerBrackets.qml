import QtQuick

Item {
    id: cb
    property color bracketColor: "#cfd4d8"
    property color shadowColor: "#d9000000"
    property real arm: 26
    property real thickness: 2

    //shadows (arm rect grown by 1px each side)
    Rectangle { x: -1; y: -1; width: cb.arm + 2; height: cb.thickness + 2; color: cb.shadowColor }
    Rectangle { x: -1; y: -1; width: cb.thickness + 2; height: cb.arm + 2; color: cb.shadowColor }
    Rectangle { x: cb.width - cb.arm - 1; y: -1; width: cb.arm + 2; height: cb.thickness + 2; color: cb.shadowColor }
    Rectangle { x: cb.width - cb.thickness - 1; y: -1; width: cb.thickness + 2; height: cb.arm + 2; color: cb.shadowColor }
    Rectangle { x: -1; y: cb.height - cb.thickness - 1; width: cb.arm + 2; height: cb.thickness + 2; color: cb.shadowColor }
    Rectangle { x: -1; y: cb.height - cb.arm - 1; width: cb.thickness + 2; height: cb.arm + 2; color: cb.shadowColor }
    Rectangle { x: cb.width - cb.arm - 1; y: cb.height - cb.thickness - 1; width: cb.arm + 2; height: cb.thickness + 2; color: cb.shadowColor }
    Rectangle { x: cb.width - cb.thickness - 1; y: cb.height - cb.arm - 1; width: cb.thickness + 2; height: cb.arm + 2; color: cb.shadowColor }

    //bright arms
    Rectangle { x: 0; y: 0; width: cb.arm; height: cb.thickness; color: cb.bracketColor }
    Rectangle { x: 0; y: 0; width: cb.thickness; height: cb.arm; color: cb.bracketColor }
    Rectangle { x: cb.width - cb.arm; y: 0; width: cb.arm; height: cb.thickness; color: cb.bracketColor }
    Rectangle { x: cb.width - cb.thickness; y: 0; width: cb.thickness; height: cb.arm; color: cb.bracketColor }
    Rectangle { x: 0; y: cb.height - cb.thickness; width: cb.arm; height: cb.thickness; color: cb.bracketColor }
    Rectangle { x: 0; y: cb.height - cb.arm; width: cb.thickness; height: cb.arm; color: cb.bracketColor }
    Rectangle { x: cb.width - cb.arm; y: cb.height - cb.thickness; width: cb.arm; height: cb.thickness; color: cb.bracketColor }
    Rectangle { x: cb.width - cb.thickness; y: cb.height - cb.arm; width: cb.thickness; height: cb.arm; color: cb.bracketColor }
}