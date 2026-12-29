#!/usr/bin/env python3
"""Cut the v3 hillside sprite sheets into image sets, and draw the paper + leaf-shadow textures.

Head sheets are 3x2 grids of one species in six moods; every mood is fitted to one shared
size so swapping faces never makes a flower jump. Usage: python3 tools/import_hillside.py
"""
import json, math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art-staging/v3-hillside/sheets"
DST = ROOT / "Puzzle Garden/Assets.xcassets/Hillside"
MOODS = ["content", "delighted", "look_left", "look_right", "sulking", "asleep"]

def save(im, name):
    d = DST / f"{name}.imageset"; d.mkdir(parents=True, exist_ok=True)
    im.save(d / f"{name}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
                                                  "info": {"author": "xcode", "version": 1}}, indent=2))
    print(f"{name:28}{im.size}")

def load(name):
    a = np.array(Image.open(SRC / f"{name}.webp").convert("RGBA"))
    a[a[..., 3] < 8] = 0
    return Image.fromarray(a)

def cut(im, box):
    c = im.crop(box)
    return c.crop(c.getchannel("A").point(lambda v: 255 * (v > 60)).getbbox())

def whiten(im):
    """Lift the daisy's beige petals to clean white, leaving the yellow face alone."""
    a = np.array(im).astype(float); rgb = a[..., :3]
    sat = (rgb.max(-1) - rgb.min(-1)) / np.maximum(rgb.max(-1), 1)
    k = np.clip((0.30 - sat) / 0.12, 0, 1)[..., None] * (rgb.max(-1) > 120)[..., None]
    white = np.clip(rgb.mean(-1, keepdims=True) * 1.13 * np.array([1.0, .985, .955]), 0, 255)
    a[..., :3] = rgb * (1 - k) + white * k
    return Image.fromarray(a.astype("uint8"))

def heads():
    for s in ("marigold", "tulip", "daisy"):
        sheet = load(s)
        cells = [cut(sheet, (c * 512, r * 512, (c + 1) * 512, (r + 1) * 512)) for r in range(2) for c in range(3)]
        w = round(sum(c.width for c in cells) / 6); h = round(sum(c.height for c in cells) / 6)
        print(s, "cell sizes", [c.size for c in cells])
        k = 340 / max(w, h)
        for m, c in zip(MOODS, cells):
            if s == "daisy": c = whiten(c)
            save(c.resize((round(w * k), round(h * k)), Image.LANCZOS), f"hill_{s}_{m}")

def pieces():
    p = load("pieces")
    for name, box, size in [("stem_marigold", (0, 0, 400, 530), 300), ("stem_tulip", (400, 0, 770, 530), 380),
                            ("stem_daisy", (780, 0, 1120, 530), 330), ("bud", (1180, 0, 1536, 530), 300),
                            ("sprout", (0, 640, 340, 1024), 200), ("cat_nap", (370, 560, 850, 1024), 330),
                            ("cat_walk", (890, 535, 1536, 1024), 360)]:
        c = cut(p, box); k = size / max(c.size)
        save(c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS), f"hill_{name}")

def paper():
    """Tileable neutral-grey fibre; laid over flat colour with a soft-light blend."""
    n = 512; rng = np.random.default_rng(7); f = np.fft.fft2(rng.normal(size=(n, n)))
    y, x = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n), indexing="ij"); r = np.hypot(x, y)
    norm = lambda a: (a - a.mean()) / a.std()
    fine = norm(np.fft.ifft2(f * np.exp(-(r / .16) ** 2)).real)
    broad = norm(np.fft.ifft2(f * np.exp(-(r / .012) ** 2)).real)
    save(Image.fromarray(np.clip(128 + fine * 7 + broad * 2.5, 0, 255).astype("uint8")), "hill_paper")

def leaves():
    """Dappled leaf shadows from an unseen branch at the upper left."""
    random.seed(4); W, H = 700, 1100; a = Image.new("L", (W, H)); d = ImageDraw.Draw(a)
    for b in range(9):
        x, y = random.uniform(-80, 380), random.uniform(-60, 520); ang = random.uniform(.3, 1.0)
        for i in range(13):
            x += math.cos(ang) * 34; y += math.sin(ang) * 34; ang += random.uniform(-.16, .16)
            for side in (-1, 1):
                t = ang + side * random.uniform(.6, 1.1); L = random.uniform(50, 88)
                tip = (x + math.cos(t) * L, y + math.sin(t) * L); q = L * .23
                m = ((x + tip[0]) / 2, (y + tip[1]) / 2); nx, ny = -math.sin(t) * q, math.cos(t) * q
                d.polygon([(x, y), (m[0] + nx, m[1] + ny), tip, (m[0] - nx, m[1] - ny)], fill=255)
    a = np.array(a.filter(ImageFilter.GaussianBlur(8))).astype(float)
    y, x = np.mgrid[0:H, 0:W]; a *= np.clip(1.25 - np.hypot(x / W, y / H) * .95, 0, 1)
    out = np.zeros((H, W, 4), "uint8"); out[..., :3] = (120, 62, 30); out[..., 3] = a.clip(0, 255)
    save(Image.fromarray(out), "hill_leaf_shadow")

DST.mkdir(parents=True, exist_ok=True)
(DST / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2))
heads(); pieces(); paper(); leaves()
