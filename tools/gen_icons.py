"""Génère les icônes Android et les visuels Play Store de Build-it (Pillow).

python3 tools/gen_icons.py
-> assets/icons/ : icon_192.png, icon_fg_432.png, icon_bg_432.png, icon_mono_432.png
-> store/        : icon_512.png, feature_1024x500.png
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import math

ROOT = Path(__file__).resolve().parent.parent
S = 4  # sur-échantillonnage pour un rendu lisse

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

def gradient(w, h, top, bottom):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(1, h - 1)) + (255,))
    return img

def draw_park(d, cx, cy, size):
    """Grande roue + manège sur une pelouse isométrique, centrés en (cx, cy)."""
    u = size / 100.0
    # Pelouse en losange
    d.polygon([(cx, cy + 6*u), (cx + 44*u, cy + 28*u), (cx, cy + 50*u), (cx - 44*u, cy + 28*u)], fill=(106, 176, 76, 255))
    d.polygon([(cx - 44*u, cy + 28*u), (cx, cy + 50*u), (cx, cy + 55*u), (cx - 44*u, cy + 33*u)], fill=(78, 140, 56, 255))
    d.polygon([(cx + 44*u, cy + 28*u), (cx, cy + 50*u), (cx, cy + 55*u), (cx + 44*u, cy + 33*u)], fill=(62, 118, 44, 255))
    # Grande roue
    wx, wy, R = cx + 6*u, cy - 12*u, 30*u
    for s in (-1, 1):
        d.line([(wx + s*16*u, cy + 32*u), (wx, wy)], fill=(127, 140, 141, 255), width=int(4*u))
    d.ellipse([wx - R, wy - R, wx + R, wy + R], outline=(155, 89, 182, 255), width=int(4.5*u))
    for i in range(12):
        a = i * math.tau / 12
        x, y = wx + math.cos(a) * R, wy + math.sin(a) * R
        d.line([(wx, wy), (x, y)], fill=(210, 180, 230, 255), width=max(1, int(1.4*u)))
    cols = [(255, 201, 60), (255, 118, 117), (116, 185, 255), (85, 239, 196)]
    for i in range(12):
        a = i * math.tau / 12
        x, y = wx + math.cos(a) * R, wy + math.sin(a) * R
        d.rounded_rectangle([x - 4*u, y + 1*u, x + 4*u, y + 8*u], radius=2*u, fill=cols[i % 4] + (255,))
    d.ellipse([wx - 4*u, wy - 4*u, wx + 4*u, wy + 4*u], fill=(45, 52, 54, 255))
    # Manège au premier plan
    mx, my = cx - 18*u, cy + 30*u
    d.ellipse([mx - 16*u, my - 5*u, mx + 16*u, my + 7*u], fill=(230, 126, 34, 255))
    d.rectangle([mx - 16*u, my - 14*u, mx + 16*u, my + 1*u], fill=(253, 235, 208, 255))
    for k in range(5):
        x = mx - 12*u + k * 6*u
        d.line([(x, my - 14*u), (x, my)], fill=(241, 196, 15, 255), width=max(1, int(1.5*u)))
    # Toit rayé
    for k in range(8):
        x0 = mx - 18*u + k * 4.5*u
        d.polygon([(mx, my - 34*u), (x0, my - 14*u), (x0 + 4.5*u, my - 14*u)],
                  fill=(230, 126, 34, 255) if k % 2 == 0 else (255, 243, 224, 255))
    d.polygon([(mx, my - 34*u), (mx, my - 40*u), (mx + 7*u, my - 37*u)], fill=(231, 76, 60, 255))

def icon_square(px, bg=True, rounded=False):
    big = px * S
    img = gradient(big, big, (43, 48, 82), (27, 31, 51)) if bg else Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if bg:
        # Soleil
        d.ellipse([big*0.62, big*0.08, big*0.92, big*0.38], fill=(255, 201, 60, 255))
    draw_park(d, big / 2, big * 0.42, big * 0.78)
    img = img.resize((px, px), Image.LANCZOS)
    if rounded:
        mask = Image.new("L", (px, px), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, px - 1, px - 1], radius=px // 5, fill=255)
        img.putalpha(mask)
    return img

def adaptive_fg(px=432):
    # Contenu dans les 66 % centraux (zone de sécurité des icônes adaptatives)
    big = px * S
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw_park(d, big / 2, big * 0.43, big * 0.52)
    return img.resize((px, px), Image.LANCZOS)

def adaptive_bg(px=432):
    big = px * S
    img = gradient(big, big, (43, 48, 82), (27, 31, 51))
    d = ImageDraw.Draw(img)
    d.ellipse([big*0.6, big*0.16, big*0.82, big*0.38], fill=(255, 201, 60, 255))
    return img.resize((px, px), Image.LANCZOS)

def monochrome(px=432):
    fg = adaptive_fg(px)
    alpha = fg.split()[3]
    mono = Image.new("RGBA", (px, px), (255, 255, 255, 0))
    mono.putalpha(alpha)
    return mono

def feature_graphic():
    w, h = 1024, 500
    big = Image.new("RGBA", (w * 2, h * 2))
    g = gradient(w * 2, h * 2, (64, 115, 158), (27, 31, 51))
    big.paste(g, (0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse([1500, 80, 1760, 340], fill=(255, 201, 60, 255))
    draw_park(d, 1450, 520, 900)
    out = big.resize((w, h), Image.LANCZOS)
    # Titre en Fredoka (police du jeu)
    from PIL import ImageFont
    font_path = str(ROOT / "assets" / "fonts" / "Fredoka.ttf")
    d2 = ImageDraw.Draw(out)
    def font(size, weight):
        f = ImageFont.truetype(font_path, size)
        try:
            f.set_variation_by_axes([weight])
        except Exception:
            pass
        return f
    title = font(118, 650)
    sub = font(40, 500)
    d2.text((64 + 4, 150 + 6), "Build-it", font=title, fill=(0, 0, 0, 90))
    d2.text((64, 150), "Build-it", font=title, fill=(255, 201, 60))
    d2.text((68, 300), "Construis le parc", font=sub, fill=(245, 246, 250))
    d2.text((68, 348), "d'attractions de tes rêves", font=sub, fill=(245, 246, 250))
    return out.convert("RGB")

icons = ROOT / "assets" / "icons"
store = ROOT / "store"
icons.mkdir(parents=True, exist_ok=True)
store.mkdir(parents=True, exist_ok=True)
icon_square(192, rounded=True).save(icons / "icon_192.png")
adaptive_fg().save(icons / "icon_fg_432.png")
adaptive_bg().save(icons / "icon_bg_432.png")
monochrome().save(icons / "icon_mono_432.png")
icon_square(512).convert("RGB").save(store / "icon_512.png")
feature_graphic().save(store / "feature_1024x500.png")
print("Icônes générées dans", icons, "et", store)
