"""Pictures for the stores: python tools/store_art.py
From build/shots/<en|ru>/promo_*.jpg (see README, Stores) and the title art to store/play (Google Play) and store/itch (itch.io)."""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PLAY, ITCH = os.path.join(ROOT, "store", "play"), os.path.join(ROOT, "store", "itch")
ORANGE, TEXT = (255, 160, 70), (250, 238, 220)
ORDER = ["ally_storm1", "phone_storm1", "col_storm0", None, "phone_build", "corp_storm1", None, None]     # None: a picture of the campaigns, it is there already


def full(lang, name):
    """A window may be a little lower than the screen: cut to 16:9, 1920x1080."""
    im = Image.open(os.path.join(ROOT, "build", "shots", lang, "promo_%s.jpg" % name)).convert("RGB")
    w, h = im.size
    nw, nh = min(w, round(h * 16 / 9)), min(h, round(w * 9 / 16))
    x, y = (w - nw) // 2, (h - nh) // 2
    return im.crop((x, y, x + nw, y + nh)).resize((1920, 1080), Image.LANCZOS)


def lettered(size, box, lines, x):
    """The title art cut to `box`, darkened below, where the words are. lines: text, size, y, colour"""
    im = Image.open(os.path.join(ROOT, "assets", "ui", "menu_bg.jpg")).convert("RGB").crop(box).resize(size, Image.LANCZOS)
    w, h = size
    dark = Image.new("L", size, 0)
    d = ImageDraw.Draw(dark)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=int(235 * min(1.0, max(0.0, (y / h - 0.42) / 0.3))))
    im = Image.composite(Image.new("RGB", size, (24, 10, 6)), im, dark)
    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    for text, s, y, _ in lines:
        g.text((x, y), text, font=font(s), fill=(0, 0, 0, 255), stroke_width=4, stroke_fill=(0, 0, 0, 255))
    glow = glow.filter(ImageFilter.GaussianBlur(6))
    im.paste(glow, (0, 0), glow)
    d = ImageDraw.Draw(im)
    for text, s, y, col in lines:
        assert x + d.textlength(text, font=font(s)) < w - 20, text
        d.text((x, y), text, font=font(s), fill=col)
    return im


def font(size):
    return ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "RussoOne-Regular.ttf"), size)


os.makedirs(os.path.join(ITCH, "shots"), exist_ok=True)
os.makedirs(PLAY, exist_ok=True)
Image.open(os.path.join(ROOT, "assets", "ui", "icon.png")).convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(PLAY, "icon_512.png"))
words = {"en": "Red Dust · real-time strategy on Mars", "ru": "Красная пыль · стратегия на Марсе"}
for lang, sub in words.items():
    lettered((1024, 500), (0, 0, 1440, 703), [("MAXCRAFT", 104, 316, ORANGE), (sub, 36, 430, TEXT)], 48).save(os.path.join(PLAY, "feature_%s.png" % lang))
    for i, name in enumerate(ORDER, 1):
        if name is None:
            continue
        full(lang, name).save(os.path.join(PLAY, "%s_%d.jpg" % (lang, i)), quality=93)
        if lang == "en":
            full(lang, name).save(os.path.join(ITCH, "shots", "%d_%s.jpg" % (i, name)), quality=90)
lettered((630, 500), (150, 0, 1360, 960), [("MAXCRAFT", 96, 338, ORANGE), ("Red Dust · strategy on Mars", 32, 442, TEXT)], 36).save(os.path.join(ITCH, "cover_630x500.png"))
