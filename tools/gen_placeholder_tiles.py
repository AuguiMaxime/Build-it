"""Génère l'atlas de tuiles iso placeholder (64x32, ratio 2:1).

Usage : python3 tools/gen_placeholder_tiles.py
Sortie : assets/tiles/ground_atlas.png

Colonnes de l'atlas (doit correspondre à IsoWorld.TILE_*) :
  0 = herbe, 1 = herbe variante, 2 = chemin, 3 = entrée du parc
Remplace ce PNG par tes vraies tuiles (même taille / même ordre) quand tu les auras.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import random

TW, TH = 64, 32
TILES = [
    ((106, 176, 76), (86, 150, 60)),    # herbe
    ((118, 186, 84), (92, 158, 66)),    # herbe variante
    ((214, 196, 160), (176, 158, 124)),  # chemin
    ((220, 90, 90), (170, 60, 60)),      # entrée
]

out = Path(__file__).resolve().parent.parent / "assets" / "tiles" / "ground_atlas.png"
out.parent.mkdir(parents=True, exist_ok=True)
img = Image.new("RGBA", (TW * len(TILES), TH), (0, 0, 0, 0))
rnd = random.Random(42)

for i, (fill, edge) in enumerate(TILES):
    ox = i * TW
    d = ImageDraw.Draw(img)
    diamond = [(ox + TW / 2, 0), (ox + TW - 1, TH / 2), (ox + TW / 2, TH - 1), (ox, TH / 2)]
    d.polygon(diamond, fill=fill, outline=edge)
    # un peu de bruit pour que ça ne fasse pas trop "aplat"
    if i in (0, 1):
        for _ in range(18):
            x = rnd.uniform(ox + 16, ox + 48)
            y = rnd.uniform(9, 23)
            d.point((x, y), fill=edge)

img.save(out)
print("écrit :", out)
