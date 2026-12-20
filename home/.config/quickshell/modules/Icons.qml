pragma Singleton
import Quickshell
import QtQuick

Singleton {
    //PACEHOLDERS - real glyphs from nerdfonts.com/cheat-sheet
    readonly property string cpu: "\uf4bc"           //nf-oct-cpu
    readonly property string gpu: "\uf2db"           //nf-fa-microchip
    readonly property string memory: "\uefc5"        //nf-md-memory (ram stick)
    readonly property string tempEmpty: "\uf2cb"     //Empty temperature
    readonly property string tempQuarter: "\uf2ca"   //Quarter temperature
    readonly property string tempHalf: "\uf2c9"      //Half temperature
    readonly property string tempThreeQ: "\uf2c8"    //Three Quarter temperature
    readonly property string tempFull: "\uf2c7"      //Full temperature

    //Power Profile icons (Slient / Performance / Turbo)
    readonly property string profileSilent: "\uf186"       //nf-fa-moon
    readonly property string profileBalanced: "\uf0e4"     //nf-fa-tachometer
    readonly property string profileTurbo: "\uf135"        //nf-fa-rocket

    //GPU Mode icons (Eco / Standard / Hybrid)
    readonly property string gpuEco: "\uf06c"             //nf-fa-leaf
    readonly property string gpuStandard: "\uf042"        //nf-fa-adjust (half-filled circle)
    readonly property string gpuPerformance: "\uf0e7"     //nf-fa-bolt
}