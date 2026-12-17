#!/usr/bin/env python3
"""Génère SCUMMVM/engines/logo_data.h : logo mSCUMM en BMP 8 bits sur fond #131316,
affiché par le splash natif du moteur au lancement d'un jeu."""
import io, sys
from PIL import Image

SRC = "android/app/src/main/res/drawable-nodpi/mscumm_logo.png"
DST = "SCUMMVM/engines/logo_data.h"
BG = (0x13, 0x13, 0x16)
W = 320

logo = Image.open(SRC).convert("RGBA")
h = round(logo.height * W / logo.width)
logo = logo.resize((W, h), Image.LANCZOS)
canvas = Image.new("RGBA", logo.size, BG + (255,))
canvas.alpha_composite(logo)
img = canvas.convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
buf = io.BytesIO()
img.save(buf, format="BMP")
data = buf.getvalue()

header = open(DST, encoding="utf-8").read().split("static const byte logo_data[]")[0]
header = header.replace("//   recode ../d1 <dists/scummvm_logo.bmp >logo_data.h\n// The tool is from https://github.com/pinard/Recode",
                        "//   dev/tools/android/make_splash_logo.py (logo mSCUMM, fond #131316)")
lines = []
for i in range(0, len(data), 15):
    lines.append(" " + ", ".join(f"{b:3d}" for b in data[i:i + 15]) + ",")
open(DST, "w", encoding="utf-8").write(header + "static const byte logo_data[] = {\n" + "\n".join(lines) + "\n};\n")
print(len(data), "octets", img.size)
