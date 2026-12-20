pragma Singleton
import QtQuick

QtObject {
    property bool open: false
    property string section: "home"
    readonly property var sections: [
        { key: "home", label: "HOME" },
        { key: "network", label: "NETWORK" },
        { key: "bluetooth", label: "BLUETOOTH" }
    ]

    function indexOf(key) {
        for (var i = 0; i < sections.length; i++)
            if (sections[i].key === key) return i
        return 0
    }
    function toggle() {
        if (!open) section = "home"
        open = !open
    }
    function close() { open = false }
    function openSection(key) { section = key; open = true }
    function step(d) {
        var n = sections.length
        section = sections[(indexOf(section) + d + n) % n].key
    }
}