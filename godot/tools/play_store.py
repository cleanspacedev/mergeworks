"""Google Play's pictures from the raw ones tests/store_shots.tscn takes.
   python3 tools/play_store.py /tmp/raw out     (raw/phone 1080x1640, raw/tab7 1440x2200, raw/tab10 2560x1230)

What Google asked for in Dec 2026: icon 512x512 PNG; feature graphic 1024x500 without see-through parts;
2 to 8 phone pictures, 9:16; tablet pictures 9:16 or 16:9 with sides of 1080 to 7680; words on at most a fifth."""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
raw, out = sys.argv[1], sys.argv[2]
F = os.path.join(R, "assets", "fonts", "Philosopher-Bold.ttf")
WORDS = [("merge_c", "Merge five, jump two tiers"), ("table", "A cozy magic merge puzzle"), ("found", "68 relics to discover"), ("alchemist", "Every shelf has its own magic"),
         ("recipe", "A new puzzle every day"), ("collection", "Fill the whole collection"), ("wild", "No ads. Play offline."), ("observatory", "Merge all the way to the stars")]


def night(w, h, cx=.5, cy=.5, rays=True):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32); m = max(w, h) / 2
    x = (x - w * cx) / m; y = (y - h * cy) / m; r = np.hypot(x, y); a = np.arctan2(y, x)
    k = np.clip(r / 1.15, 0, 1)[..., None]; k = k * k * (3 - 2 * k)
    c = np.array([104, 52, 152]) * (1 - k) + np.array([20, 9, 52]) * k
    if rays: c = c + np.array([34, 20, 34]) * (np.clip((np.sin(a * 16) / 2 + .05) / .35, 0, 1) * np.clip(1.2 - r, 0, 1))[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8))


def words(im, text, box, big, fill=(255, 224, 160)):
    d = ImageDraw.Draw(im); x0, y0, x1, y1 = box
    while ImageFont.truetype(F, big).getlength(text) > x1 - x0: big -= 1
    f = ImageFont.truetype(F, big); at = ((x0 + x1) / 2, (y0 + y1) / 2)
    s = Image.new("RGBA", im.size, (0, 0, 0, 0)); ImageDraw.Draw(s).text((at[0], at[1] + big * .06), text, font=f, fill=(8, 2, 24, 220), anchor="mm")
    im.paste(Image.new("RGB", im.size, (8, 2, 24)), (0, 0), s.filter(ImageFilter.GaussianBlur(big * .08)).getchannel("A"))
    d.text(at, text, font=f, fill=fill, anchor="mm")


def shots(kind, w, h, big):
    os.makedirs(os.path.join(out, kind), exist_ok=True); n = 0
    for name, text in WORDS:
        p = os.path.join(raw, kind, name + ".png")
        if not os.path.exists(p): continue
        g = Image.open(p).convert("RGB"); n += 1
        assert g.width == w and g.height <= h, (p, g.size)
        top = h - g.height; im = night(w, h, .5, top / 2 / h)
        im.paste(g, (0, top)); d = ImageDraw.Draw(im); d.rectangle((0, top - max(3, w // 270), w, top), fill=(214, 160, 84))
        words(im, text, (w * .06, 0, w * .94, top), big)
        im.save(os.path.join(out, kind, f"{n}-{name.split('_')[0]}.png"), optimize=True)
    print(kind, n)


def feature():
    im = night(1024, 500, .5, .42); fr = Image.open(os.path.join(R, "tools", "store", "front.png")).convert("RGBA")
    def put(p, size, x, y, turn=0):
        i = Image.open(p).convert("RGBA").resize((size, size), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True)
        s = Image.new("RGBA", im.size, (0, 0, 0, 0)); s.paste((6, 0, 20, 150), (int(x - i.width / 2 + 6), int(y - i.height / 2 + 12)), i.getchannel("A")); im.paste(Image.new("RGB", im.size, (6, 0, 20)), (0, 0), s.filter(ImageFilter.GaussianBlur(9)).getchannel("A"))
        im.paste(i, (int(x - i.width / 2), int(y - i.height / 2)), i)
    I = lambda t: os.path.join(R, "assets", "icons", f"t{t:02d}.png")
    for t, z, x, y, r in [(15, 170, 92, 118, 8), (13, 176, 204, 340, 0), (11, 150, 84, 372, -10), (14, 176, 928, 122, -6), (17, 170, 812, 350, 0), (6, 146, 940, 372, 8), (5, 112, 226, 112, 0), (12, 130, 796, 116, 14)]: put(I(t), z, x, y, r)
    words(im, "MergeWorks", (285, 160, 739, 280), 112); words(im, "68 magic relics to discover", (300, 285, 724, 345), 36, (240, 226, 255))
    im.save(os.path.join(out, "feature-graphic-1024x500.png"), optimize=True)


os.makedirs(out, exist_ok=True)
Image.open(os.path.join(R, "assets", "ui", "icon.png")).convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(out, "icon-512.png"), optimize=True)
feature()
shots("phone", 1080, 1920, 76)
shots("tab7", 1440, 2560, 104)
shots("tab10", 2560, 1440, 88)
