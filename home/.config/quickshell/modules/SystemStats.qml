pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property real cpuPercent: 0
    property real memPercent: 0
    property real tempCelsius: 0

    property real _prevIdle: -1
    property real _prevTotal: -1

    readonly property string statText: statFile.text()
    readonly property string memText: memFile.text()
    readonly property string tempText: tempFile.text()

    FileView { id: statFile; path: "/proc/stat" }
    FileView { id: memFile;  path: "/proc/meminfo" }
    FileView { id: tempFile; path: "/sys/class/hwmon/hwmon8/temp1_input" }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: { statFile.reload(); memFile.reload(); tempFile.reload(); }
    }

    onStatTextChanged: {
        if (!statText) return;
        const parts = statText.split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        const idle  = parts[3] + parts[4];                      //idle + iowait
        const total = parts.reduce((a, b) => a + b, 0);

        if (root._prevTotal >= 0) {
            const totalDelta = total - root._prevTotal;
            const idleDelta  = idle  - root._prevIdle;
            if (totalDelta > 0)
                root.cpuPercent = Math.round((1 - idleDelta / totalDelta) * 100);
        }
        root._prevIdle  = idle;
        root._prevTotal = total;
    }

    onMemTextChanged: {
        if (!memText) return;
        const total = memText.match(/MemTotal:\s+(\d+)/);
        const avail = memText.match(/MemAvailable:\s+(\d+)/);
        if (total && avail)
            root.memPercent = Math.round((1 - Number(avail[1]) / Number(total[1])) * 100);
    }

    onTempTextChanged: {
        if (!tempText) return;
        root.tempCelsius = Math.round(Number(tempText.trim()) / 1000);
    }
}