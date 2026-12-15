"""Regenerates favicon PNGs and the social share image (run: python3 scripts/make_brand_assets.py).
favicon.svg is hand-written to match. Needs Pillow."""
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

NAVY, DEEP, GOLD, WHITE = (10, 18, 48), (21, 36, 92), (255, 200, 61), (255, 255, 255)
S = 1024  # draw big, downsample

def star(cx, cy, r, rot=-90):
    pts = []
    for i in range(10):
        a = math.radians(rot + i * 36)
        rr = r if i % 2 == 0 else r * 0.42
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts

def icon(size, rounded=True, pad=0.0):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if rounded:
        d.rounded_rectangle((0, 0, S - 1, S - 1), radius=int(S * 0.22), fill=NAVY)
    else:
        d.rectangle((0, 0, S, S), fill=NAVY)
    # pin: circle head + pointed tail
    cx, cy, r = S / 2, S * 0.37 + pad * S, S * 0.25 * (1 - pad * 2)
    tip = (cx, cy + r * 2.0)
    ang = math.radians(38)
    d.polygon([(cx - r * math.sin(ang) * 1.0 - 0, cy + r * math.cos(ang)), tip, (cx + r * math.sin(ang), cy + r * math.cos(ang))], fill=GOLD)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=GOLD)
    d.ellipse((cx - r * 0.66, cy - r * 0.66, cx + r * 0.66, cy + r * 0.66), fill=NAVY)
    d.polygon(star(cx, cy + r * 0.04, r * 0.52), fill=GOLD)
    return im.resize((size, size), Image.LANCZOS)

icon(32).save("public/favicon-32.png")
icon(180, rounded=False, pad=0.06).convert("RGB").save("public/apple-touch-icon.png")
icon(192).save("public/icon-192.png")
icon(512).save("public/icon-512.png")

def font(size):
    for p in ("/System/Library/Fonts/Supplemental/Arial Black.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/Library/Fonts/Arial Bold.ttf"):
        try: return ImageFont.truetype(p, size)
        except OSError: pass
    return ImageFont.load_default()

W, H = 1200, 630
og = Image.new("RGB", (W, H), NAVY)
g = ImageDraw.Draw(og)
for y in range(H):  # vertical gradient
    t = y / H
    g.line([(0, y), (W, y)], fill=tuple(int(DEEP[i] * (1 - t) + NAVY[i] * t) for i in range(3)))
og.paste(icon(300), (90, 165), icon(300))
t = ImageDraw.Draw(og)
t.text((440, 170), "LOCAL", font=font(120), fill=WHITE)
t.text((440, 285), "LEGENDS", font=font(120), fill=GOLD)
t.text((444, 440), "Trivia for the people who live there.", font=font(36), fill=(190, 200, 235))
t.text((444, 495), "Party  ·  Solo  ·  Challenge a friend", font=font(30), fill=(150, 165, 215))
og.save("public/og-image.png", optimize=True)
