//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick
import "modules"

//--- SHELL ROOT -----------------------------------
//Every Quickshell config starts from exactly one ShellRoot
//This is not itself a visual element - it's the container for all windows/panels the shell creates
ShellRoot {
    PanelWindow {
        //--- GEOMETRY ------------------------------
        id: bar

        //Anchoring top+bottom+left with no "right" makes this a vertical bar docked to the left edge, like a classic status bar's "position": "left"
        anchors {
            top: true
            bottom: true
            left: true
        }

        //Vertical bar's "thickness" is its width, not height
        implicitWidth: 40

        color: "transparent"

        Workspaces {
            id: ws
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 10
        }

        Cava {
            id: cavaBar
            anchors.horizontalCenter: parent.horizontalCenter
            y: ws.y + ws.height + 8

            Behavior on y {
                NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutCubic }
            }
        }

        Clock {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 10
        }

        PowerControlsIcon {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 55
        }

        Battery {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 90
        }

        Connectivity {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 120
        }

        NotificationTrayIcon {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 170
        }

        RecordingTrayIcon {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 205
        }

        TimeIndicator {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 245
        }

        VolumeOSD {}

        PowerControlsOSD {}

        NotificationsOSD {}

        NotificationsHistoryPanel {}

        RecordingOptionsMenu {}

        ScreenshotController {}
        
        ScreenshotSelector {}

        ScreenshotEditor {}

        ClipboardController {}

        ClipboardPanel {}

        BrightnessOSD {}

        ClockPanel {}

        HubPanel {}

        CheatsheetController {}

        MediaController {}

        MediaPanel { cavaLevels: cavaBar.levels }

        CheatsheetPanel {}

        TimeDaemon {}

        LockController {}

        PowerPolicy {}

        LockSettingsPanel {}

        WallpaperController {}

        WallpaperLayer {}
        
        WallpaperPicker {}

        OverviewController {}

        OverviewPanel {}
    }
}