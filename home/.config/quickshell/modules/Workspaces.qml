import QtQuick
import Quickshell.Hyprland

//--- WORKSPACE COLUMN --------------------------------------------
//Persistent workspaces (1-4) were already set up on the Hyprland side, so Hyprland.workspaces.values should list all four even when empty, sorted by id
Column {
    spacing: 2
    
    Repeater {
        model: Hyprland.workspaces.values

        WorkspaceButton {
            required property var modelData
            workspace: modelData
        }
    }
}