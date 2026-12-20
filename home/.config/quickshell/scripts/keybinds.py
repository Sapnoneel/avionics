#!/usr/bin/env python3
"""Parse hl.bind() lines from hyprland.lua, merge curated labels, print JSON
   keybinds.py          -> JSON for the cheat sheet panel
   keybinds.py --check  -> human summary (parsed / skipped / unlabeled / stale)"""
import json
import os
import re
import sys

HOME = os.path.expanduser("~")
LUA = os.path.join(HOME, ".config/hypr/hyprland.lua")
LABELS = os.path.join(HOME, ".config/quickshell/scripts/keybind-labels.json")

GROUP_ORDER = ["APPS", "WINDOWS", "WORKSPACES", "RICE PANELS", "POWER & LOCK", "CAPTURE", "MEDIA & SYSTEM", "OTHER"]

KEYNAMES = {
    "ESCAPE": "ESC", "SPACE": "SPACE", "LEFT": "←", "RIGHT": "→", "UP": "↑", "DOWN": "↓",
    "PRINT": "PRTSC", "MOUSE_DOWN": "SCROLL ↓", "MOUSE_UP": "SCROLL ↑",
    "MOUSE:272": "LMB", "MOUSE:273": "RMB",
    "XF86AUDIORAISEVOLUME": "VOL+", "XF86AUDIOLOWERVOLUME": "VOL−",
    "XF86AUDIOMUTE": "MUTE", "XF86AUDIOMICMUTE": "MIC",
    "XF86MONBRIGHTNESSUP": "BRIGHT+", "XF86MONBRIGHTNESSDOWN": "BRIGHT−",
    "XF86AUDIONEXT": "NEXT", "XF86AUDIOPAUSE": "PAUSE",
    "XF86AUDIOPLAY": "PLAY", "XF86AUDIOPREV": "PREV",
}

def balanced(s, start):
    """s[start] is just after '(' ; return the text up to the matching ')'"""
    depth, q, i = 1, None, start
    while i < len(s):
        c = s[i]
        if q:
            if c == "\\":
                i += 1
            elif c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "(":
            depth -= 1
            if depth == 0:
                return s[start:i]
        i += 1
    return None

def split_args(s):
    """Split on top-level commas (respects quotes and (), {}, [])"""
    out, cur, depth, q, i = [], [], 0, None, 0
    while i < len(s):
        c = s[i]
        if q:
            cur.append(c)
            if c == "\\" and i + 1 < len(s):
                cur.append(s[i + 1])
                i += 1
            elif c == q:
                q = None
        elif c in "\"'":
            q = c
            cur.append(c)
        elif c in "({[":
            depth += 1
            cur.append(c)
        elif c in ")}]":
            depth -= 1
            cur.append(c)
        elif c == "," and depth == 0:
            out.append("".join(cur).strip())
            cur = []
        else:
            cur.append(c)
        i += 1
    if cur:
        out.append("".join(cur).strip())
    return out

def eval_str(expr, env):
    """Evaluate  a .. "lit" .. b  (string literals and known locals); None id unknown"""
    res = ""
    for part in [p.strip() for p in expr.split("..")]:
        if len(part) >= 2 and part[0] in "\"'" and part[-1] == part[0]:
            res += part[1:-1]
        elif part in env:
            res += env[part]
        else:
            return None
    return res

def describe(action, env):
    m = re.match(r"hl\.dsp\.exec_cmd\((.*)\)$", action, re.S)
    if m:
        cmd = eval_str(m.group(1).strip(), env)
        if cmd is None:
            return "run command"
        m2 = re.search(r"qs ipc call (\S+)\s*(\S*)", cmd)
        if m2:
            return ("ipc " + m2.group(1) + " " + m2.group(2)).strip()
        return cmd if len(cmd) < 40 else cmd[:37] + "..."
    m = re.match(r"hl\.dsp\.([\w.]+)\((.*)\)$", action, re.S)
    if m:
        extra = " ".join(v.strip('"') for _, v in re.findall(r'(\w+)\s*=\s*("[^"]*"|[\w.+-]+)', m.group(2)))
        return (m.group(1) + " " + extra).strip()
    return action[:40]

def main():
    check = "--check" in sys.argv

    with open(LUA, encoding="utf-8") as f:
        src = f.read().splitlines()
    with open(LABELS, encoding="utf-8") as f:
        cfg = json.load(f)
    labels = cfg.get("labels", {})

    env = {}
    for line in src:
        m = re.match(r'\s*local\s+(\w+)\s*=\s*"([^"]*)"\s*(--.*)?$', line)
        if m:
            env[m.group(1)] = m.group(2)

    binds, skipped = [], []
    for n, line in enumerate(src, 1):
        s = line.strip()
        if s.startswith("--"):
            continue
        k = s.find("hl.bind(")
        if k < 0:
            continue
        inner = balanced(s, k + len("hl.bind("))
        args = split_args(inner) if inner is not None else []
        combo = eval_str(args[0], env) if args else None
        if combo is None or len(args) < 2:
            skipped.append((n, s))
            continue
        parts = [p.strip() for p in combo.split("+") if p.strip()]
        bid = "+".join(p.upper() for p in parts)
        binds.append({"id": bid, "parts": parts, "auto": describe(args[1], env)})

    groups = {g: [] for g in GROUP_ORDER}
    unlabeled = []
    for b in binds:
        keys = [KEYNAMES.get(p.upper(), p.upper()) for p in b["parts"]]
        if b["id"] in labels:
            grp, label = labels[b["id"]]
            auto = False
        else:
            grp, label, auto = "OTHER", b["auto"], True
            unlabeled.append(b["id"])
        groups.setdefault(grp, []).append({"keys": keys, "label": label, "auto": auto})

    for e in cfg.get("extras", []):
        groups.setdefault(e["group"], []).append({"keys": e["keys"], "label": e["label"], "auto": False})

    seen = {b["id"] for b in binds}
    stale = [k for k in labels if k not in seen]

    if check:
        print("parsed binds:   ", len(binds))
        print("skipped lines:  ", len(skipped))
        for n, s in skipped:
            print("   line %d: %s" % (n, s))
        print("unlabeled (OTHER):", unlabeled or "none")
        print("stale labels:   ", stale or "none")
        return

    out = [{"name": g, "items": groups[g]} for g in GROUP_ORDER if groups.get(g)]
    print(json.dumps({"groups": out}, ensure_ascii=False))

main()