#!/usr/bin/env python3
"""wall-palette: derive the rice theme roles from a wallpaper

   wall-palette.py show IMAGE [IMAGE ...]   swatches in the terminal
   wall-palette.py json IMAGE [N]           JSON (roles + accent candidates), N = candidate index
"""
import sys
import os
import re
import shutil
import subprocess
import json
import colorsys
import hashlib
from PIL import Image, ImageOps

def clamp(v, lo, hi):
    return max(lo, min(hi, v))

def hx(h, s, l):
    r, g, b = colorsys.hls_to_rgb(h % 1.0, clamp(l, 0.0, 1.0), clamp(s, 0.0, 1.0))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))

def hue_dist(a, b):
    d = abs(a - b) % 1.0
    return min(d, 1.0 - d)

def analyze(path):
    im = Image.open(still_of(path)).convert("RGB")
    im.thumbnail((160, 160))
    q = im.quantize(colors=24, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette() or []
    cols = q.getcolors() or []
    total = float(sum(n for n, _ in cols)) or 1.0
    out = []
    for n, i in cols:
        if len(pal) < 3 * i + 3:
            continue
        r, g, b = pal[3 * i:3 * i + 3]
        h, l, s = colorsys.rgb_to_hls(r / 255.0, g / 255.0, b / 255.0)
        mx = max(r, g, b) / 255.0
        mn = min(r, g, b) / 255.0
        out.append({"share": n / total, "h": h, "l": l, "s": s, "chroma": mx - mn, "v": mx})
    return out

def pick(clusters, n=4):
    scored = []
    for c in clusters:
        if c["chroma"] < 0.15 or c["v"] < 0.30:
            continue
        score = (c["share"] ** 0.5) * c["chroma"] * (0.4 + 0.66 * c["v"])
        scored.append((score, c))
    scored.sort(key=lambda t: -t[0])
    picked = []
    for _, c in scored:
        if all(hue_dist(c["h"], p["h"]) > 0.06 for p in picked):
            picked.append(c)
        if len(picked) >= n:
            break
    return picked

def vivid(c):
    return (c["h"], clamp(c["s"], 0.50, 0.90), clamp(c["l"], 0.52, 0.68))

def roles_for(a, b):
    H, Sa, La = a
    H2, S2, L2 = b
    r = {}
    r["accent"] = hx(H, Sa, La)
    r["accent2"] = hx(H2, S2, L2)
    r["bg"] = hx(H, 0.20, 0.06)
    r["surface"] = hx(H, 0.14, 0.15)
    r["field"] = hx(H, 0.14, 0.095)
    r["border"] = hx(H, 0.10, 0.25)
    r["hairline"] = hx(H, 0.12, 0.19)
    r["dim"] = hx(H, 0.12, 0.48)
    r["faint"] = hx(H, 0.10, 0.31)
    r["textMuted"] = hx(H, 0.10, 0.65)
    r["text"] = hx(H, 0.20, 0.93)
    r["hud"] = hx(H, 0.67, 0.33)
    r["hudHot"] = hx(H, max(Sa, 0.85), 0.58)
    r["hudText"] = hx(H + 0.04, 0.85, 0.75)
    r["hudBg"] = hx(H, 0.45, 0.06)
    r["hudSel"] = hx(H, 0.50, 0.11)
    r["hudLine"] = hx(H, 0.45, 0.12)
    r["hudDeep"] = hx(H, 0.40, 0.035)
    r["hudWarn"] = hx(H, 0.60, 0.14)
    r["hudMute"] = hx(H, 0.60, 0.20)
    r["hudSub"] = hx(H + 0.04, 0.30, 0.50)
    r["hudBody"] = hx(H + 0.05, 0.25, 0.76)
    r["ink"] = hx(H, 0.06, 0.82)
    r["inkMuted"] = hx(H, 0.05, 0.58)
    r["pcbBg"] = hx(H, 0.35, 0.03)
    r["pcbTrace"] = hx(H, 0.40, 0.26)
    r["pcbPart"] = hx(H, 0.35, 0.36)
    r["pcbSocket"] = hx(H2, 1.0, 0.70)
    r["pcbGlow"] = hx(H, 1.0, 0.80)
    r["lockScene"] = hx(H, 0.50, 0.37)
    r["lockGhost"] = hx(H, 0.22, 0.63)
    r["lockBeam"] = hx(H, 1.0, 0.87)
    return r

SCREEN = (1920, 1080)                 #monitor size the wallpaper is cropped to (same as PreserveAspectCrop)
BAR_W = 40                            #bar width in px
ZONE_H = 300                          #height of the top / bottom zones that hold bar items

def hexa(alpha, hv):
    return "#%02x%s" % (alpha, hv[1:])

def lum(r, g, b):
    def lin(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)

def lum_range(im, box):
    data = im.crop(box).tobytes()
    vals = sorted(lum(data[i], data[i + 1], data[i + 2]) for i in range(0, len(data) - 2, 3))
    n = len(vals)
    return vals[int(n * 0.10)], vals[min(n - 1, int(n * 0.90))]

def wants_light_fg(lo, hi):
    #worst-case contrast of a white vs a black foreground over the zone's darkest / brightest pixels
    return 1.05 / (hi + 0.05) >= (lo + 0.05) / 0.05

def zone_colors(light, H):
    if light:
        fg, dim = hx(H, 0.20, 0.94), hx(H, 0.14, 0.74)
        return fg, dim, hexa(0x28, fg)
    fg, dim = hx(H, 0.35, 0.08), hx(H, 0.25, 0.22)
    return fg, dim, hexa(0xA0, hx(H, 0.20, 0.94))

def bar_roles(path, H):
    s = 4
    im = ImageOps.fit(Image.open(still_of(path)).convert("RGB"), (SCREEN[0] // s, SCREEN[1] // s), Image.Resampling.BILINEAR)
    w, h = BAR_W // s, ZONE_H // s
    top_light = wants_light_fg(*lum_range(im, (0, 0, w, h)))
    bot_light = wants_light_fg(*lum_range(im, (0, im.height - h, w, im.height)))
    tf, td, tb = zone_colors(top_light, H)
    bf, bd, _ = zone_colors(bot_light, H)
    roles = {"barTopFg": tf, "barTopDim": td, "barTopBtn": tb, "barBotFg": bf, "barBotDim": bd}
    return roles, top_light, bot_light

def build(path, which=0, custom=None):
    cl = analyze(path)
    cands = pick(cl, 4)
    if not cands:                 #dark or muted image: take its most colourful cluster
        tinted = sorted([c for c in cl if c["chroma"] >= 0.05], key=lambda c: -c["chroma"])
        cands = tinted[:1]
    mono = len(cands) == 0
    if mono:
        cands = [{"h": 0.55, "s": 0.60, "l": 0.60, "share": 1.0}]
    if custom:
        cr, cg, cb = int(custom[1:3], 16) / 255.0, int(custom[3:5], 16) / 255.0, int(custom[5:7], 16) / 255.0
        ch, cli, cs = colorsys.rgb_to_hls(cr, cg, cb)
        a = (ch, clamp(cs, 0.25, 1.0), clamp(cli, 0.40, 0.75))
        b = ((ch + 0.09) % 1.0, a[1], a[2])
        which = -1
    else:
        which = clamp(which, 0, len(cands) - 1)
        a = vivid(cands[which])
        b = None
        for i, c in enumerate(cands):
            if i != which and hue_dist(c["h"], a[0]) >= 0.10:
                b = vivid(c)
                break
        if b is None:
            b = ((a[0] + 0.09) % 1.0, a[1], a[2])
    roles = roles_for(a, b)
    bar, top_light, bot_light = bar_roles(path, a[0])
    roles.update(bar)
    return {
        "image": path,
        "mono": mono,
        "accentIndex": which,
        "custom": custom or "",
        "candidates": [hx(*vivid(c)) for c in cands],
        "barFg": {"top": "light" if top_light else "dark", "bottom": "light" if bot_light else "dark"},
        "roles": roles,
    }

GROUPS = [
    ("CORE", ["accent", "accent2", "bg", "surface", "field", "border", "hairline", "dim", "faint", "textMuted", "text"]),
    ("HUD", ["hud", "hudHot", "hudText", "hudBg", "hudSel", "hudLine", "hudDeep", "hudWarn", "hudMute", "hudSub", "hudBody"]),
    ("MISC", ["ink", "inkMuted", "pcbBg", "pcbTrace", "pcbPart", "pcbSocket", "pcbGlow", "lockScene", "lockGhost", "lockBeam"]),
]

def block(name, hv):
    r, g, b = int(hv[1:3], 16), int(hv[3:5], 16), int(hv[5:7], 16)
    fg = "0;0;0" if (0.299 * r + 0.587 * g + 0.114 * b) / 255.0 > 0.5 else "255;255;255"
    return "\x1b[48;2;%d;%d;%dm\x1b[38;2;%sm %s \x1b[0m" % (r, g, b, fg, name)

def show(path):
    d = build(path)
    print("\n" + path.split("/")[-1] + ("   (mono: no vivid colors found)" if d["mono"] else ""))
    print("  accent candidates: " + " ".join(block("c%d" % (i + 1), c) for i, c in enumerate(d["candidates"])))
    print("  bar foreground: top=%s  bottom=%s" % (d["barFg"]["top"], d["barFg"]["bottom"]))
    for title, names in GROUPS:
        print("  " + title)
        for i in range(0, len(names), 6):
            print("    " + " ".join(block(n, d["roles"][n]) for n in names[i:i + 6]))

RICE = os.path.expanduser("~/.config/rice")
THEME = RICE + "/theme.json"
STORE = RICE + "/palettes.json"

def load_json(path):
    try:
        with open(path) as f:
            return json.load(f)
    except Exception:
        return {}

def save_inplace(path, data):
    text = json.dumps(data, indent=2)
    with open(path, "w") as f:              #in place (no rename), the Quickshell file watcher follows it
        f.write(text)

HYPR_DIR = os.path.expanduser("~/.config/hypr")

def hypr_apply(roles):
    a, b, c = roles["accent"][1:], roles["accent2"][1:], roles["faint"][1:]
    act = ("rgba(%see)" % a, "rgba(%see)" % b)
    ina = "rgba(%saa)" % c
    lua = 'return {\n  active = { "%s", "%s" },\n  inactive = "%s",\n}\n' % (act[0], act[1], ina)
    try:
        os.makedirs(HYPR_DIR, exist_ok=True)
        with open(HYPR_DIR + "/themeColors.lua", "w") as f:
            f.write(lua)
    except Exception:
        pass
    expr = 'hl.config({ general = { col = { active_border = { colors = {"%s", "%s"}, angle = 45 }, inactive_border = "%s" } } })' % (act[0], act[1], ina)
    try:
        subprocess.run(["hyprctl", "eval", expr], timeout=3, capture_output=True)
    except Exception:
        pass

KITTY_DIR = os.path.expanduser("~/.config/kitty")

def hue_of(hv):
    r, g, b = int(hv[1:3], 16) / 255.0, int(hv[3:5], 16) / 255.0, int(hv[5:7], 16) / 255.0
    return colorsys.rgb_to_hls(r, g, b)[0]

def mean_lum(path):
    im = Image.open(still_of(path)).convert("RGB")
    im.thumbnail((64, 64))
    data = im.tobytes()
    n = len(data) // 3
    if n == 0:
        return 0.1
    return sum(lum(data[i], data[i + 1], data[i + 2]) for i in range(0, n * 3, 3)) / n

def kitty_opacity(L):
    t = clamp((L - 0.05) / 0.30, 0.0, 1.0)
    return round(0.30 + 0.35 * t, 2)        #0.30 on dark wallpapers ... 0.65 on bright ones

def ansi_colors(H):
    hues = [0.0, 0.33, 0.13, 0.60, 0.83, 0.50]         #red green yellow blue magenta cyan
    c = {0: hx(H, 0.15, 0.16), 8: hx(H, 0.12, 0.36), 7: hx(H, 0.10, 0.80), 15: hx(H, 0.15, 0.95)}
    for i, h in enumerate(hues):
        c[1 + i] = hx(h, 0.60, 0.58)
        c[9 + i] = hx(h, 0.75, 0.70)
    return c

def kitty_apply(roles, L):
    ansi = ansi_colors(hue_of(roles["accent"]))
    out = ["# generated by wall-palette.py - do not edit"]
    out.append("foreground " + roles["text"])
    out.append("background " + roles["bg"])
    out.append("selection_foreground " + roles["bg"])
    out.append("selection_background " + roles["accent"])
    out.append("cursor " + roles["accent"])
    out.append("cursor_text_color " + roles["bg"])
    out.append("url_color " + roles["accent2"])
    out.append("active_border_color " + roles["accent"])
    out.append("inactive_border_color " + roles["border"])
    out.append("background_opacity %.2f" % kitty_opacity(L))
    for i in range(16):
        out.append("color%d %s" % (i, ansi[i]))
    try:
        os.makedirs(KITTY_DIR, exist_ok=True)
        with open(KITTY_DIR + "/theme.conf", "w") as f:
            f.write("\n".join(out) + "\n")
        subprocess.run(["pkill", "-USR1", "-x", "kitty"], timeout=3)
    except Exception:
        pass

ROFI_DIR = os.path.expanduser("~/.config/rofi")

def rofi_apply(roles):
    rows = [
        ("c-bg", roles["bg"] + "d9"),
        ("c-field", roles["field"]),
        ("c-border", roles["border"]),
        ("c-text", roles["text"]),
        ("c-muted", roles["textMuted"]),
        ("c-accent", roles["accent"]),
        ("c-accent2", roles["accent2"]),
        ("c-onaccent", roles["bg"]),
        ("c-sel", roles["accent"] + "33"),
        ("c-hair", roles["hairline"]),
    ]
    text = "* {\n" + "".join("    %s: %s;\n" % (k, v) for k, v in rows) + "}\n"
    try:
        os.makedirs(ROFI_DIR, exist_ok=True)
        with open(ROFI_DIR + "/colors.rasi", "w") as f:
            f.write(text)
    except Exception:
        pass

VSC_SETTINGS = os.path.expanduser("~/.config/Code/User/settings.json")
MARK_A = "// >>> rice-theme (generated by wall-palette.py, do not edit)"
MARK_B = "// <<< rice-theme"

def vscode_apply(roles):
    r = roles
    ansi = ansi_colors(hue_of(r["accent"]))
    c = {
        "focusBorder": r["accent"],
        "foreground": r["text"],
        "descriptionForeground": r["textMuted"],
        "editor.background": r["bg"],
        "editor.foreground": r["text"],
        "editor.selectionBackground": r["accent"] + "44",
        "editor.lineHighlightBackground": r["surface"] + "88",
        "editorCursor.foreground": r["accent"],
        "editorLineNumber.foreground": r["faint"],
        "editorLineNumber.activeForeground": r["accent"],
        "editorGroupHeader.tabsBackground": r["bg"],
        "tab.activeBackground": r["surface"],
        "tab.inactiveBackground": r["bg"],
        "tab.activeBorderTop": r["accent"],
        "tab.activeForeground": r["text"],
        "tab.inactiveForeground": r["dim"],
        "sideBar.background": r["field"],
        "sideBar.border": r["hairline"],
        "sideBarTitle.foreground": r["textMuted"],
        "sideBarSectionHeader.background": r["bg"],
        "activityBar.background": r["bg"],
        "activityBar.foreground": r["accent"],
        "activityBar.inactiveForeground": r["dim"],
        "activityBarBadge.background": r["accent"],
        "activityBarBadge.foreground": r["bg"],
        "titleBar.activeBackground": r["bg"],
        "titleBar.activeForeground": r["textMuted"],
        "titleBar.inactiveBackground": r["bg"],
        "statusBar.background": r["hud"],
        "statusBar.foreground": r["text"],
        "statusBar.noFolderBackground": r["hud"],
        "statusBar.debuggingBackground": r["accent2"],
        "panel.background": r["bg"],
        "panel.border": r["hairline"],
        "panelTitle.activeBorder": r["accent"],
        "list.activeSelectionBackground": r["hudSel"],
        "list.activeSelectionForeground": r["text"],
        "list.focusBackground": r["hudSel"],
        "list.hoverBackground": r["surface"],
        "button.background": r["accent"],
        "button.foreground": r["bg"],
        "input.background": r["field"],
        "input.border": r["border"],
        "inputOption.activeBorder": r["accent"],
        "badge.background": r["accent"],
        "badge.foreground": r["bg"],
        "progressBar.background": r["accent"],
        "scrollbarSlider.background": r["accent"] + "33",
        "scrollbarSlider.hoverBackground": r["accent"] + "55",
        "textLink.foreground": r["accent2"],
        "terminal.background": r["bg"],
        "terminal.foreground": r["text"],
        "terminalCursor.foreground": r["accent"],
        "terminal.selectionBackground": r["accent"] + "44",
    }
    names = ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"]
    for i, n in enumerate(names):
        c["terminal.ansi" + n] = ansi[i]
        c["terminal.ansiBright" + n] = ansi[8 + i]
    body = json.dumps({"workbench.colorCustomizations": c}, indent=4)[1:-1].strip()
    block = MARK_A + "\n    " + body + ",\n    " + MARK_B
    try:
        os.makedirs(os.path.dirname(VSC_SETTINGS), exist_ok=True)
        if not os.path.exists(VSC_SETTINGS):
            with open(VSC_SETTINGS, "w") as f:
                f.write("{\n}\n")
        with open(VSC_SETTINGS) as f:
            text = f.read()
        bak = VSC_SETTINGS + ".rice-bak"
        if not os.path.exists(bak):
            shutil.copy(VSC_SETTINGS, bak)
        pat = re.compile(re.escape(MARK_A) + r".*?" + re.escape(MARK_B), re.S)
        if pat.search(text):
            text = pat.sub(lambda m: block, text)
        else:
            i = text.index("{")
            text = text[:i + 1] + "\n    " + block + "\n" + text[i + 1:]
        with open(VSC_SETTINGS, "w") as f:
            f.write(text)
    except Exception:
        pass

BTOP_DIR = os.path.expanduser("~/.config/btop/themes")

def btop_apply(roles):
    r = roles
    H, H2 = hue_of(r["accent"]), hue_of(r["accent2"])
    low, low2, hot = hx(H, 0.55, 0.40), hx(H2, 0.55, 0.40), "#ff6b5a"
    t = [
        ("main_bg", ""), ("main_fg", r["text"]), ("title", r["text"]), ("hi_fg", r["accent"]),
        ("selected_bg", r["hud"]), ("selected_fg", r["text"]), ("inactive_fg", r["dim"]),
        ("graph_text", r["textMuted"]), ("meter_bg", r["hairline"]), ("proc_misc", r["accent2"]),
        ("cpu_box", r["accent"]), ("mem_box", r["accent2"]), ("net_box", r["accent2"]),
        ("proc_box", r["accent"]), ("div_line", r["border"]),
    ]
    grads = [
        ("temp", (low, r["accent"], hot)),
        ("cpu", (low, r["accent"], hot)),
        ("process", (low, r["accent"], hot)),
        ("used", (low, r["accent"], hot)),
        ("free", (low2, hx(H2, 0.70, 0.55), r["accent2"])),
        ("available", (low2, hx(H2, 0.70, 0.55), r["accent2"])),
        ("cached", (low, hx(H, 0.70, 0.55), r["accent"])),
        ("download", (low2, r["accent2"], hx(H2, 0.90, 0.80))),
        ("upload", (low, r["accent"], hx(H, 0.90, 0.80))),
    ]
    for name, (a, m, e) in grads:
        t += [(name + "_start", a), (name + "_mid", m), (name + "_end", e)]
    text = "# generated by wall-palette.py - do not edit\n" + "".join('theme[%s]="%s"\n' % kv for kv in t)
    try:
        os.makedirs(BTOP_DIR, exist_ok=True)
        with open(BTOP_DIR + "/rice.theme", "w") as f:
            f.write(text)
        subprocess.run(["pkill", "-USR2", "-x", "btop"], timeout=3)
    except Exception:
        pass

FF_DIR = os.path.expanduser("~/.config/fastfetch")
FF_MARK = "// generated by wall-palette.py"

def sgr(hv):
    return "38;2;%d;%d;%d" % (int(hv[1:3], 16), int(hv[3:5], 16), int(hv[5:7], 16))

def fastfetch_apply(roles):
    r = roles
    mods = [
        "title", "separator",
        {"type": "os", "key": "OS"},
        {"type": "host", "key": "HOST"},
        {"type": "kernel", "key": "KERNEL"},
        {"type": "uptime", "key": "UPTIME"},
        {"type": "packages", "key": "PKGS"},
        {"type": "shell", "key": "SHELL"},
        {"type": "wm", "key": "WM"},
        {"type": "terminal", "key": "TERM"},
        {"type": "cpu", "key": "CPU"},
        {"type": "gpu", "key": "GPU"},
        {"type": "memory", "key": "MEM"},
        {"type": "disk", "key": "DISK"},
        {"type": "battery", "key": "BAT"},
        "break", "colors",
    ]
    cfg = {
        "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
        "logo": {
            "type": "auto",
            "color": {"1": sgr(r["accent"]), "2": sgr(r["accent2"]), "3": sgr(r["text"])},
            "padding": {"top": 1, "right": 3},
        },
        "display": {"separator": " > ", "color": {"keys": sgr(r["accent"]), "title": sgr(r["accent2"])}},
        "modules": mods,
    }
    path = FF_DIR + "/config.jsonc"
    try:
        if os.path.exists(path):
            with open(path) as f:
                if not f.readline().startswith(FF_MARK):
                    return
        os.makedirs(FF_DIR, exist_ok=True)
        with open(path, "w") as f:
            f.write(FF_MARK + " - do not edit (change the module list in the script)\n")
            f.write(json.dumps(cfg, indent=2) + "\n")
    except Exception:
        pass

GTK_DIRS = [os.path.expanduser("~/.config/gtk-3.0"), os.path.expanduser("~/.config/gtk-4.0")]
GTK_MARK = "/* generated by wall-palette.py"

def gtk_apply(roles):
    r = roles
    pairs = [
        ("theme_bg_color", r["bg"]), ("theme_fg_color", r["text"]),
        ("theme_base_color", r["field"]), ("theme_text_color", r["text"]),
        ("theme_selected_bg_color", r["accent"]), ("theme_selected_fg_color", r["bg"]),
        ("insensitive_bg_color", r["surface"]), ("insensitive_fg_color", r["dim"]),
        ("insensitive_base_color", r["field"]),
        ("theme_unfocused_bg_color", r["bg"]), ("theme_unfocused_fg_color", r["textMuted"]),
        ("theme_unfocused_base_color", r["field"]), ("theme_unfocused_text_color", r["textMuted"]),
        ("theme_unfocused_selected_bg_color", r["hud"]), ("theme_unfocused_selected_fg_color", r["text"]),
        ("borders", r["border"]), ("unfocused_borders", r["hairline"]),
        ("link_color", r["accent2"]), ("content_view_bg", r["field"]),
        ("accent_bg_color", r["accent"]), ("accent_fg_color", r["bg"]), ("accent_color", r["accent"]),
        ("window_bg_color", r["bg"]), ("window_fg_color", r["text"]),
        ("view_bg_color", r["field"]), ("view_fg_color", r["text"]),
        ("headerbar_bg_color", r["bg"]), ("headerbar_fg_color", r["text"]),
        ("sidebar_bg_color", r["field"]), ("sidebar_fg_color", r["text"]),
        ("card_bg_color", r["surface"]), ("card_fg_color", r["text"]),
        ("popover_bg_color", r["surface"]), ("popover_fg_color", r["text"]),
    ]
    text = GTK_MARK + " - do not edit */\n" + "".join("@define-color %s %s;\n" % kv for kv in pairs)
    for d in GTK_DIRS:
        path = d + "/gtk.css"
        try:
            if os.path.exists(path):
                with open(path) as f:
                    if not f.readline().startswith(GTK_MARK):
                        continue
            os.makedirs(d, exist_ok=True)
            with open(path, "w") as f:
                f.write(text)
        except Exception:
            pass

def parse_sel(sel, entry):
    #sel: None = the saved choice, "#rrggbb" = a custom accent, digits = a candidate index
    if sel is not None and re.fullmatch(r"#[0-9a-fA-F]{6}", sel):
        return int(entry.get("accent", 0)), sel.lower()
    if sel is not None and re.fullmatch(r"[0-9]+", sel):
        return int(sel), None
    if entry.get("custom"):
        return int(entry.get("accent", 0)), entry["custom"]
    return int(entry.get("accent", 0)), None

SDDM_USER_CONF = "/usr/share/sddm/themes/rice-sddm/theme.conf.user"

def sddm_apply(r):
    try:
        if not os.access(SDDM_USER_CONF, os.W_OK):
            return
        plate = "#e6" + r["bg"][1:7]
        txt = ("[General]\n"
               "sceneColor=%s\nghostColor=%s\nbeamColor=%s\naccentColor=%s\n"
               "bgColor=%s\ntextColor=%s\nmutedColor=%s\ndimColor=%s\nlineColor=%s\nplateColor=%s\n"
               % (r["lockScene"], r["lockGhost"], r["lockBeam"], r["accent"],
                  r["bg"], r["text"], r["textMuted"], r["dim"], r["hairline"], plate))
        with open(SDDM_USER_CONF, "w") as f:
            f.write(txt)
    except Exception:
        pass

def apply(path, sel=None):
    path = os.path.abspath(path)
    store = load_json(STORE)
    entry = store.get(path, {})
    which, custom = parse_sel(sel, entry)
    d = build(path, which, custom)
    keep = d["accentIndex"] if d["accentIndex"] >= 0 else which
    store[path] = {"accent": keep, "custom": custom or ""}
    os.makedirs(RICE, exist_ok=True)
    save_inplace(STORE, store)
    theme = load_json(THEME)
    theme.update(d["roles"])                       #keeps keys which are not generated (danger, dangerDim, ...)
    save_inplace(THEME, theme)
    hypr_apply(d["roles"])
    kitty_apply(d["roles"], mean_lum(path))
    rofi_apply(d["roles"])
    vscode_apply(d["roles"])
    btop_apply(d["roles"])
    fastfetch_apply(d["roles"])
    gtk_apply(d["roles"])
    sddm_apply(d["roles"])
    print(json.dumps({"accentIndex": d["accentIndex"], "candidates": d["candidates"]}))

VIDEO_EXT = (".mp4", ".webm", ".mkv", ".mov")
POSTER_DIR = os.path.expanduser("~/.cache/rice/posters")

def still_of(path):
    #images are their own still; videos get a cached poster frame
    if not path.lower().endswith(VIDEO_EXT):
        return path
    key = hashlib.sha1(os.path.abspath(path).encode()).hexdigest()[:16]
    out = POSTER_DIR + "/" + key + ".jpg"
    try:
        if os.path.exists(out) and os.path.getmtime(out) >= os.path.getmtime(path):
            return out
        os.makedirs(POSTER_DIR, exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "1", "-i", path, "-frames:v", "1", "-vf", "scale=1920:-2", out], timeout=30)
        if not os.path.exists(out):               #clip shorter than 1 s: take the first frame
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-frames:v", "1", "-vf", "scale=1920:-2", out], timeout=30)
    except Exception:
        pass
    return out if os.path.exists(out) else path

def video_size(path):
    try:
        r = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", path], capture_output=True, text=True, timeout=15)
        w, h = r.stdout.strip().split(",")[:2]
        return [int(w), int(h)]
    except Exception:
        return [0, 0]

def poster(paths):
    print(json.dumps({p: still_of(p) for p in paths}))

def meta(paths):
    out = {}
    for p in paths:
        if p.lower().endswith(VIDEO_EXT):
            out[p] = video_size(p)
            continue
        try:
            with Image.open(p) as im:
                out[p] = [im.width, im.height]
        except Exception:
            out[p] = [0, 0]
    print(json.dumps(out))

def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "show":
        for p in a[1:]:
            show(p)
    elif len(a) >= 2 and a[0] == "json":
        entry = load_json(STORE).get(os.path.abspath(a[1]), {})
        which, custom = parse_sel(a[2] if len(a) > 2 else None, entry)
        print(json.dumps(build(a[1], which, custom)))
    elif len(a) >= 2 and a[0] == "apply":
        apply(a[1], a[2] if len(a) > 2 else None)
    elif len(a) >= 2 and a[0] == "meta":
        meta(a[1:])
    elif len(a) >= 2 and a[0] == "poster":
        poster(a[1:])
    else:
        print(__doc__)
        sys.exit(1)

if __name__ == "__main__":
    main()