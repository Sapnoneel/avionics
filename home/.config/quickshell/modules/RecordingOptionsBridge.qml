pragma Singleton
import QtQuick

QtObject {
    property bool menuVisible: false

    function open()   { menuVisible = true }
    function close()  { menuVisible = false }
    function toggle() { menuVisible = !menuVisible }
}