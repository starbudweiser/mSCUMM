#!/usr/bin/env python3
"""Pied du « m » du splash animé (couche 6) : redessine un contour d'épaisseur égale autour du vert
(il était plus épais à droite, d'environ 8 px) et rend transparent tout le reste.
Usage : fix_logo_foot_layer.py entrée.png sortie.png"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

im = np.array(Image.open(sys.argv[1]).convert("RGBA")).astype(int)
r, g, b, a = (im[..., i] for i in range(4))
P = 20  # marge : le haut de la couche est tronqué, le vert doit déborder au-dessus
G0 = (g > r + 20) & (a > 20)
G = np.pad(G0, P, mode="edge")
G = ndi.binary_opening(G, iterations=1)
def disk(n):
    y, x = np.ogrid[-n:n + 1, -n:n + 1]
    return (x * x + y * y) <= n * n
ring = ndi.binary_dilation(G, structure=disk(8)) & ~G
inner = ndi.binary_dilation(G, structure=disk(6)) & ~G
G, ring, inner = (m[P:-P, P:-P] for m in (G, ring, inner))
out = np.zeros_like(im)
out[G] = im[G]
ring[:4] = False; inner[:4] = False   # bord tronqué du haut : pas de trait
out[ring] = [58, 58, 58, 219]   # même gris et même opacité que le contour d'origine
Image.fromarray(out.astype("uint8"), "RGBA").save(sys.argv[2])
