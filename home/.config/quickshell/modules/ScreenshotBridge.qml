pragma Singleton
import QtQuick
import Quickshell

QtObject {
    //idle | capturing | ready | error
    property string phase: "idle"
    //region | fullscreen | window
    property string mode: ""
    property string shotPath: ""
    property string errorText: ""

    //Region crop inside the frozen frame, in image pixels, cropW/cropH = 0 means "no crop"
    property int cropX: 0
    property int cropY: 0
    property int cropW: 0
    property int cropH: 0

    property string saveDir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    property string saveDirLabel: "~/Pictures/Screenshots"

    function confirmRegion(x, y, w, h) {
        cropX = x; cropY = y; cropW = w; cropH = h
        phase = "ready"
    }
    function cancel() { phase = "idle" }
}