pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

//--- THEME SINGLETON --------------------------------------
//Reads ~/.config/rice/theme.json and updates live whenever the file changes (auto-themer writes it)
//Roles are mutable and animated; old property names are kept as aliases so existing modules are untouched
Singleton {
    id: root

    //--- CORE ROLES (default = the current look) ------------------------------
    property color accent: "#cba6f7"
    property color accent2: "#f38ba8"
    property color bg: "#101010"
    property color surface: "#24242c"
    property color dim: "#6c7086"
    property color textMuted: "#9a9aad"
    property color text: "#e8e8f0"
    property color border: "#3a3a44"
    property color field: "#16161b"
    property color danger: "#ff8a7a"
    property color dangerDim: "#8f1c1c"

    //--- HUD FAMILY (red panels: clipboard, notifications...) - the themer will derive these from the accent later ----------------
    property color hud: "#8f1c1c"          //borders, dim accent
    property color hudHot: "#ff4c29"       //alerts: private mode, critical
    property color hudText: "#ffb27a"      //bright text / highlights
    property color hudBg: "#150808"        //field / button background
    property color hudSel: "#2a0d0d"       //selected row
    property color hudLine: "#2a1010"      //row border
    property color hudDeep: "#0c0505"      //thumbnail well
    property color hudWarn: "#3a0d0d"      //armed chip background
    property color hudMute: "#5a1515"      //placeholder / glow
    property color hudSub: "#a8745a"       //footer hints
    property color hudBody: "#d8c3b0"      //row text
    property color ink: "#cfd4d8"          //neutral HUD lines / brackets
    property color inkMuted: "#8a9096"     //neutral HUD telemetry text
    property color faint: "#4a4a55"        //hints, placeholder, disabled text
    property color hairline: "#2a2a35"     //1px separators

    //circuit-board artwork (power menu) - no Behavior on purpose: heavy canvas, rarely visible
    property color pcbBg: "#050a08"
    property color pcbTrace: "#2a5c4a"
    property color pcbPart: "#3a7a63"
    property color pcbSocket: "#66ccff"
    property color pcbGlow: "#9dfff0"

    //lockscreen "auto" palette (ASCII scene / dissolve ghost / dissolve beam) - defaults = teal preset
    property color lockScene: "#2f6f8f"
    property color lockGhost: "#8da2b8"
    property color lockBeam: "#bfe9ff"

    //bar items (the bar is transparent): foreground colors that contrast with the wallpaper behind each zone
    property color barTopFg: "#ecedf6"
    property color barTopDim: "#a9adbd"
    property color barTopBtn: "#28ecedf5"
    property color barBotFg: "#ecedf5"
    property color barBotDim: "#a9adbd"

    //Retint animation - the transition code can change this per transition
    property int tintMs: 600

    //--- MOTION TOKENS (shared by every module; change here = whole shell changes feel) ------------------
    readonly property int durFast: 120           //hover, press, small state flips
    readonly property int durNormal: 220         //tiles, rows, toggles
    readonly property int durSlow: 380           //panel open/close
    readonly property int durPage: 340           //slide between sections
    readonly property int stagger: 28            //per-item delay for list/tile entrances
    readonly property real popScale: 0.96        //start scale for panels popping in
    readonly property real pressScale: 0.97      //scale while pressed

    //cubic-bezier curves for easing.bezierCurve (use with easing.type: Easing.BezierSpline)
    readonly property var curveOut: [0.16, 1, 0.3, 1, 1, 1]        //expo-out feel: fast start, long soft landing
    readonly property var curveIn: [0.7, 0, 0.84, 0, 1, 1]         //quick exit
    readonly property var curveStd: [0.4, 0, 0.2, 1, 1, 1]         //general move
    Behavior on accent { ColorAnimation { duration: root.tintMs } }
    Behavior on accent2 { ColorAnimation { duration: root.tintMs } }
    Behavior on bg { ColorAnimation { duration: root.tintMs } }
    Behavior on surface { ColorAnimation { duration: root.tintMs } }
    Behavior on dim { ColorAnimation { duration: root.tintMs } }
    Behavior on textMuted { ColorAnimation { duration: root.tintMs } }
    Behavior on text { ColorAnimation { duration: root.tintMs } }
    Behavior on border { ColorAnimation { duration: root.tintMs } }
    Behavior on field { ColorAnimation { duration: root.tintMs } }
    Behavior on danger { ColorAnimation { duration: root.tintMs } }
    Behavior on dangerDim { ColorAnimation { duration: root.tintMs } }
    Behavior on hud { ColorAnimation { duration: root.tintMs } }
    Behavior on hudHot { ColorAnimation { duration: root.tintMs } }
    Behavior on hudText { ColorAnimation { duration: root.tintMs } }
    Behavior on hudBg { ColorAnimation { duration: root.tintMs } }
    Behavior on hudSel { ColorAnimation { duration: root.tintMs } }
    Behavior on hudLine { ColorAnimation { duration: root.tintMs } }
    Behavior on hudDeep { ColorAnimation { duration: root.tintMs } }
    Behavior on hudWarn { ColorAnimation { duration: root.tintMs } }
    Behavior on hudMute { ColorAnimation { duration: root.tintMs } }
    Behavior on hudSub { ColorAnimation { duration: root.tintMs } }
    Behavior on hudBody { ColorAnimation { duration: root.tintMs } }
    Behavior on ink { ColorAnimation { duration: root.tintMs } }
    Behavior on inkMuted { ColorAnimation { duration: root.tintMs } }
    Behavior on faint { ColorAnimation { duration: root.tintMs } }
    Behavior on hairline { ColorAnimation { duration: root.tintMs } }
    Behavior on barTopFg { ColorAnimation { duration: root.tintMs } }
    Behavior on barTopDim { ColorAnimation { duration: root.tintMs } }
    Behavior on barTopBtn { ColorAnimation { duration: root.tintMs } }
    Behavior on barBotFg { ColorAnimation { duration: root.tintMs } }
    Behavior on barBotDim { ColorAnimation { duration: root.tintMs } }

    //--- LEGACY NAMES (aliases of the roles above) ----------------------------------------
    readonly property color wsInactiveBg: barTopBtn
    readonly property color wsInactiveFg: barTopDim
    readonly property color wsHoverBg: barTopBtn
    readonly property color wsHoverFg: barTopFg
    readonly property color wsActiveBg: accent
    readonly property color wsActiveFg: "#11111b"
    readonly property color wsUrgentBg: accent2
    readonly property color wsUrgentFg: "#11111b"
    readonly property color wsNumberFg: barTopFg
    readonly property color barBg: bg
    readonly property color textMain: text

    //--- FILE LOADER --------------------------------------------------------------
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const raw = text()
            //file caught mid-write (truncated) - the next change event carries the full content
            if (!raw || raw.trim() === "") return
            try {
                const t = JSON.parse(raw)
                for (const k in t)
                    if (typeof t[k] === "string" && root[k] !== undefined) root[k] = t[k]
            } catch (e) {
                console.log("Theme: bad theme.json", e)
            }
        }
    }
}