import QtQuick

//--- DOT-MATRIX TEXT -----------------------------------------
//Renders text ass a grid of dots (5x7 per character) instead of a font glyph - keeps the volume readout visually "made of the same particles" as ParticleSlider
//Hand-authored bitmap font below - custom pixel art, not from external spec
//Only contains the glyphs this OSD actually needs (digits, %, MUTE letters)
Item {
    id: root

    property string text: ""
    property color dotColor: "white"
    property real dotRadius: 1.3
    property real dotSpacing: 3         //px between dot centers, within and between glyphs
    property real charGap: 1            //extra empty columns between characters

    readonly property int glyphCols: 5
    readonly property int glyphRows: 7

    implicitWidth: text.length > 0 ? text.length * (glyphCols * dotSpacing) + Math.max(0, text.length - 1) * (charGap * dotSpacing) : 0
    implicitHeight: glyphRows * dotSpacing

    readonly property var font: ({
        "0": ["01110","10001","10011","10101","11001","10001","01110"],
        "1": ["00100","01100","00100","00100","00100","00100","01110"],
        "2": ["01110","10001","00001","00010","00100","01000","11111"],
        "3": ["11111","00010","00100","00010","00001","10001","01110"],
        "4": ["00010","00110","01010","10010","11111","00010","00010"],
        "5": ["11111","10000","11110","00001","00001","10001","01110"],
        "6": ["00110","01000","10000","11110","10001","10001","01110"],
        "7": ["11111","00001","00010","00100","01000","01000","01000"],
        "8": ["01110","10001","10001","01110","10001","10001","01110"],
        "9": ["01110","10001","10001","01111","00001","00010","01100"],
        "%": ["11001","11010","00100","01000","10011","10011","00000"],
        "M": ["10001","11011","10101","10101","10001","10001","10001"],
        "U": ["10001","10001","10001","10001","10001","10001","01110"],
        "T": ["11111","00100","00100","00100","00100","00100","00100"],
        "E": ["11111","10000","11110","10000","10000","10000","11111"],
        " ": ["00000","00000","00000","00000","00000","00000","00000"]
    })

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = root.dotColor;

            let advance = root.glyphCols * root.dotSpacing + root.charGap * root.dotSpacing;

            for (let i = 0; i < root.text.length; i++) {
                let ch = root.text[i];
                let bitmap = root.font[ch];
                if (!bitmap) continue;                   //unknown char - skips rather than crashing

                let charX = i * advance;

                for (let row = 0; row < root.glyphRows; row++) {
                    let bits = bitmap[row];
                    for (let col = 0; col < root.glyphCols; col++) {
                        if (bits[col] === "1") {
                            let dx = charX + col * root.dotSpacing + root.dotSpacing / 2;
                            let dy = row * root.dotSpacing + root.dotSpacing / 2;
                            ctx.beginPath();
                            ctx.arc(dx, dy, root.dotRadius, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }
    }

    onTextChanged: canvas.requestPaint()
    onDotColorChanged: canvas.requestPaint()
    Component.onCompleted: canvas.requestPaint()
}