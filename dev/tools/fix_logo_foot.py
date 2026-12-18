#!/usr/bin/env python3
"""Recentre le contour sombre autour du pied du « m » (il débordait d'environ 8 px vers la droite).
On redessine l'anneau d'égale épaisseur autour de la partie verte et on rend aux lettres leur remplissage.
Usage : fix_logo_foot.py entrée.png sortie.png"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

src, dst = sys.argv[1], sys.argv[2]
im = np.array(Image.open(src).convert("RGBA")).astype(int)
H, W, _ = im.shape
X0, X1, Y0, Y1 = 395, 575, 290, 372           # fenêtre du pied
r, g, b, a = (im[..., i] for i in range(4))
green = (g > r + 25) & (a > 128)
win = np.zeros_like(green); win[Y0:Y1, X0:X1] = True
G = green & win
yy, xx = np.ogrid[-12:13, -12:13]
disk = (xx * xx + yy * yy) <= 12 * 12
ring = ndi.binary_dilation(G, structure=disk) & ~G
yy2, xx2 = np.ogrid[-10:11, -10:11]
inner = ndi.binary_dilation(G, structure=((xx2 * xx2 + yy2 * yy2) <= 100)) & ~G

out = im.copy()
letter = (r > 140) & (abs(r - g) < 12) & (a > 128)
for y in range(Y0, Y1):
    cols = np.where(ring[y])[0]
    if len(cols) == 0: continue
    xr_ring = cols.max()
    # premier pixel de lettre à droite de l'anneau
    xs = np.where(letter[y, xr_ring + 1:X1])[0]
    if len(xs) == 0: continue
    xl = xr_ring + 1 + xs[0]
    if xl - xr_ring > 1:
        out[y, xr_ring + 1:xl] = np.median(im[y, xl + 6:xl + 16], axis=0).astype(int)   # remplissage de lettre
    # anneau propre : gris puis sombre
    for x in cols:
        out[y, x] = [77, 77, 77, 255] if inner[y, x] else [42, 42, 42, 255]
Image.fromarray(out.astype("uint8"), "RGBA").save(dst)
