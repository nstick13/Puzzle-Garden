#!/usr/bin/env python3
"""Cut the v3 hillside sprite sheets into image sets, and draw the paper + leaf-shadow textures.

Head sheets are 3x2 grids of one species in six moods; every mood is fitted to one shared
size so swapping faces never makes a flower jump. Usage: python3 tools/import_hillside.py
"""
import json, math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art-staging/v3-hillside/sheets"
HEADS, PARTS = SRC.parent / "heads", SRC.parent / "parts"
DST = ROOT / "Puzzle Garden/Assets.xcassets/Hillside"
MOODS = ["content", "delighted", "look_left", "look_right", "sulking", "asleep"]

def save(im, name):
    d = DST / f"{name}.imageset"; d.mkdir(parents=True, exist_ok=True)
    im.save(d / f"{name}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
                                                  "info": {"author": "xcode", "version": 1}}, indent=2))
    print(f"{name:28}{im.size}")

def load(name, folder=None):
    a = np.array(Image.open((folder or SRC) / f"{name}.webp").convert("RGBA"))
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

def apart(sheet):
    """Every separate piece on a sheet, whatever cell it strays into, in reading order (3x2)."""
    mask = np.array(sheet)[..., 3] > 60
    labels, n = ndimage.label(mask); found = []
    for i, box in enumerate(ndimage.find_objects(labels), 1):
        if (labels[box] == i).sum() < 1500: continue
        y, x = box; a = np.array(sheet.crop((x.start - 3, y.start - 3, x.stop + 3, y.stop + 3)))
        keep = np.pad(labels[box] == i, 3); a[~ndimage.binary_dilation(keep, iterations=3)] = 0
        found.append(((y.start + y.stop) // 2 // 490, (x.start + x.stop) // 2, Image.fromarray(a)))
    found.sort(key=lambda f: f[:2]); assert len(found) == 6, len(found)
    return [f[2].crop(f[2].getchannel("A").point(lambda v: 255 * (v > 60)).getbbox()) for f in found]

def heads():
    old = ("marigold", "tulip", "daisy")
    for s in old + tuple(sorted(p.stem for p in HEADS.glob("*.webp"))):
        if s in old:
            sheet = load(s)
            cells = [cut(sheet, (c * 512, r * 512, (c + 1) * 512, (r + 1) * 512)) for r in range(2) for c in range(3)]
        else:
            cells = apart(load(s, HEADS))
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

def parts():
    """Stems (top row) and faceless small plants (bottom row), three species to a sheet."""
    for f in sorted(PARTS.glob("*.webp")):
        a, b, c = f.stem.split("-"); p = apart(load(f.stem, PARTS))
        names = [f"stem_{a}", f"stem_{b}", "snail", f"mini_{a}", f"mini_{b}", "cat_boat"] if c == "extras" else \
                [f"stem_{a}", f"stem_{b}", f"stem_{c}", f"mini_{a}", f"mini_{b}", f"mini_{c}"]
        for name, im in zip(names, p):
            k = min(1, (330 if name.startswith("stem") else 280) / max(im.size))
            save(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS), f"hill_{name}")

def visitors():
    """Hidden garden visitors, one of which turns up somewhere on the hill each day."""
    for name, im in zip(["bee", "ladybird", "frog", "hedgehog", "mole", "duck"], apart(load("sheet-1", SRC.parent / "visitors"))):
        k = 260 / max(im.size)
        save(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS), f"hill_visitor_{name}")

def butterfly():
    """Settles on every patch in full bloom. Body and one wing apart, so the wings can flap."""
    a = np.array(load("butterfly", SRC.parent / "visitors")); y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    body = (np.hypot(x - 510, y - 336) < 92) | ((y > 400) & (abs(x - 509) < 47)) | ((y < 262) & (abs(x - 511) < 206) & (a[..., :3].max(-1) < 165))
    body &= a[..., 3] > 8
    b, w = a.copy(), a.copy(); b[~body] = 0; w[(x > 509) | (ndimage.binary_dilation(body, iterations=2))] = 0
    lab, _ = ndimage.label(b[..., 3] > 60); b[lab != lab[600, 509]] = 0
    lab, n = ndimage.label(w[..., 3] > 60); sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    w[~np.isin(lab, [i + 1 for i, v in enumerate(sizes) if v > 20000])] = 0
    for name, im in (("body", b), ("wing", w)):   # both keep the full canvas, so they line up
        save(Image.fromarray(im).resize((220, 220), Image.LANCZOS), f"hill_butterfly_{name}")

def golden():
    """A gold-paper copy of every small plant: petals and fruit turn gold, greenery stays green."""
    for f in sorted(DST.glob("hill_mini_*.imageset/*.png")):
        if f.stem.endswith("_gold"): continue
        a = np.array(Image.open(f).convert("RGBA")).astype(float); rgb = a[..., :3]
        hsv = np.array(Image.fromarray(rgb.astype("uint8")).convert("HSV")).astype(float)
        hue, sat = hsv[..., 0] * 360 / 255, hsv[..., 1] / 255
        yellow = f.stem.endswith("buttercup")   # its petals sit next to its leaves in hue
        green = (hue > (54 if yellow else 46 if f.stem.endswith("pear") else 40)) & (hue < 190) & (sat > .12)
        if f.stem.endswith("pear"): green &= rgb.max(-1) < 178
        wood = (hue < 40) & (sat > .25) & (rgb.max(-1) < 135) & (np.arange(len(a))[:, None] > len(a) * .62)
        k = ndimage.gaussian_filter((~(green | wood)).astype(float), .8)[..., None]
        lum = rgb @ np.array([.3, .59, .11]); on = (k[..., 0] > .5) & (a[..., 3] > 200)
        v = np.clip((lum - np.percentile(lum[on], 3)) / (np.ptp(np.percentile(lum[on], [3, 97])) + 1), 0, 1)
        stops = np.array([[150, 92, 14], [236, 172, 40], [255, 226, 128]], float)
        gold = np.stack([np.interp(v, [0, .5, 1], stops[:, c]) for c in range(3)], -1)
        a[..., :3] = rgb * (1 - k) + gold * k
        save(Image.fromarray(a.astype("uint8")), f"{f.stem}_gold")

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
heads(); pieces(); parts(); visitors(); butterfly(); golden(); paper(); leaves()
