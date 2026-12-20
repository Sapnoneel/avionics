#!/usr/bin/env python3
#Builds modules/shaders/glyphs.png: the ASCII ramp as a strip of 32x64 cells (white glyph on black)
import os
import subprocess
from PIL import Image, ImageDraw, ImageFont

RAMP = " .:-=+*#%@"
CW, CH = 32, 64
OUT = os.path.expanduser("~/.config/quickshell/modules/shaders/glyphs.png")

def find_font():
    for q in ("JetBrainsMono Nerd Font Mono", "monospace"):
        r = subprocess.run(["fc-match", "-f", "%{file}", q], capture_output=True, text=True)
        if r.stdout.strip():
            return r.stdout.strip()
    return None

path = find_font()
font = ImageFont.truetype(path, 50) if path else ImageFont.load_default()
img = Image.new("L", (CW * len(RAMP), CH), 0)
d = ImageDraw.Draw(img)
for i, ch in enumerate(RAMP):
    bb = d.textbbox((0, 0), ch, font=font)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    d.text((i * CW + (CW - w) // 2 - bb[0], (CH - h) // 2 - bb[1]), ch, fill=255, font=font)
img.save(OUT)
print("font:", path)
print("saved", OUT, img.size)