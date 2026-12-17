#!/usr/bin/env python3
"""Remplace logo.bmp / logo_small.bmp du thème scummmodern par le logo mSCUMM
(fond magenta 255,0,255 = transparence du thème) et met à jour scummmodern.zip."""
import os, shutil, subprocess, tempfile
from PIL import Image

SRC = "android/app/src/main/res/drawable-nodpi/mscumm_logo.png"
THEME = "SCUMMVM/gui/themes/scummmodern"
ZIP = os.path.abspath("SCUMMVM/gui/themes/scummmodern.zip")
MAGENTA = (255, 0, 255)

def make(w, h, path):
    logo = Image.open(SRC).convert("RGBA")
    s = h / logo.height
    logo = logo.resize((max(1, round(logo.width * s)), h), Image.LANCZOS)
    out = Image.new("RGB", (w, h), MAGENTA)
    x = (w - logo.width) // 2
    px = logo.load()
    for yy in range(h):
        for xx in range(logo.width):
            r, g, b, a = px[xx, yy]
            if a >= 128:
                out.putpixel((x + xx, yy), (r, g, b))
    out.save(path, format="BMP")

make(287, 80, f"{THEME}/logo.bmp")
make(144, 40, f"{THEME}/logo_small.bmp")
tmp = tempfile.mkdtemp()
for n in ("logo.bmp", "logo_small.bmp"):
    shutil.copy(f"{THEME}/{n}", tmp)
subprocess.check_call(["zip", "-q", "-j", ZIP, "logo.bmp", "logo_small.bmp"], cwd=tmp)
print("OK")
