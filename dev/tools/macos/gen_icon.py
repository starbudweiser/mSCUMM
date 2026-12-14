#!/usr/bin/env python3
"""Génère assets/AppIcon-1024.png (squircle plat, sans ombre ni contour, logo officiel ScummVM) et assets/AppIcon.icns."""
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets"
ASSETS.mkdir(exist_ok=True)
SRC_ICON = ROOT / "SCUMMVM" / "dists" / "android" / "store" / "scummvm_icon_512.png"

SIZE = 1024
BOX = 824
MARGIN = (SIZE - BOX) // 2
RADIUS = int(BOX * 0.227)  # squircle macOS standard

canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
mask = Image.new("L", (SIZE, SIZE), 0)
draw = ImageDraw.Draw(mask)
draw.rounded_rectangle([MARGIN, MARGIN, MARGIN + BOX, MARGIN + BOX], radius=RADIUS, fill=255)

# Fond plat sombre neutre (sans dégradé, sans ombre, sans contour) mettant en valeur le « S » vert officiel
bg = Image.new("RGBA", (SIZE, SIZE), (28, 28, 31, 255))
canvas.paste(bg, (0, 0), mask)

logo = Image.open(SRC_ICON).convert("RGBA")
target_w = int(BOX * 0.72)
ratio = target_w / max(logo.width, logo.height)
logo_resized = logo.resize((int(logo.width * ratio), int(logo.height * ratio)), Image.Resampling.LANCZOS)
lx = (SIZE - logo_resized.width) // 2
ly = (SIZE - logo_resized.height) // 2
canvas.alpha_composite(logo_resized, (lx, ly))

out_png = ASSETS / "AppIcon-1024.png"
canvas.save(out_png, "PNG")

out_icns = ASSETS / "AppIcon.icns"
canvas.save(
    out_icns,
    format="ICNS",
    sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)],
)

print(f"OK : {out_png} + {out_icns}")
