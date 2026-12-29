#!/usr/bin/env python3
"""Fit the four v3 landscapes into one hill and export them as aligned layers.

Every layer is placed in one shared canvas (see LAYERS), so the app can stack them with no
joins to line up. Paths, flowers and the uncoloured look are added in the app.
Usage: python3 tools/build_hill_scene.py [preview.png]
"""
import json, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art-staging/v3-hillside/scenery"
DST = ROOT / "Puzzle Garden/Assets.xcassets/Hillside"
W, H = 1536, 2540
# name: (scale, y of the image's top, rows shown, seed)
LAYERS = {"meadow": (.87, -235, 1024, 1), "pond": (.935, 235, 1024, 2),
          "orchard": (.97, 950, 1024, 3), "flowerbeds": (1.0, 1625, 900, 4)}
# Rounded shoulders where bare land meets a side: (left top, radius, right top, radius), image px.
SHOULDERS = {"meadow": (640, 40, 640, 40), "pond": (190, 210, 160, 230), "orchard": (500, 55, 565, 75), "flowerbeds": (165, 45, 160, 190)}

def load(name):
    a = np.array(Image.open(SRC / f"{name}.webp").convert("RGBA")); a[a[..., 3] < 10] = 0
    return a

def noise(n, seed, scale, amp):
    r = np.random.default_rng(seed).normal(size=n + 8 * scale)
    k = np.exp(-.5 * (np.arange(-3 * scale, 3 * scale + 1) / scale) ** 2)
    v = np.convolve(r, k / k.sum(), "same")[4 * scale:4 * scale + n]
    return v / (np.abs(v).max() + 1e-9) * amp

def tear(a, seed, bottom, corners):
    """Give the straight left, right (and hill-bottom) sides a torn paper edge with a lit rim."""
    h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]
    edge = lambda s, n: 15 + noise(n, s, 60, 11) + noise(n, s + 50, 5, 2.5)
    d = np.minimum(x - edge(seed, h)[:, None], (w - 1 - x) - edge(seed + 9, h)[:, None])
    if bottom: d = np.minimum(d, (h - 1 - y) - edge(seed + 20, w)[None, :])
    lt, lr, rt, rr = corners
    for top, rad, dist in ((lt, lr, x), (rt, rr, w - 1 - x)):
        drop = top + rad * .75 * (1 - np.sqrt(np.clip(1 - np.clip(1 - (dist - 14) / rad, 0, 1) ** 2, 0, 1)))
        zone = (dist < rad + 14) & (y > top - 45) & (y < top + rad + 40)
        d = np.where(zone, np.minimum(d, (y - drop) * .8 + 1), d)
    rim = np.clip(1 - np.abs(d - 3) / 4, 0, 1)[..., None] * .6
    out = a.astype(float); out[..., :3] = out[..., :3] * (1 - rim) + np.array([236, 230, 190]) * rim
    out[..., 3] *= np.clip(d + .5, 0, 1)
    return out.astype("uint8")

def soften(a):
    """Calm the orchard's lime grass towards the olive of its neighbours; leaves fruit alone."""
    f = a.astype(float); rgb = f[..., :3]; g = rgb.mean(-1, keepdims=True)
    lime = np.clip((rgb[..., 1] - rgb[..., 0]) / 14 + .4, 0, 1)[..., None] * (np.arange(len(a)) > 470)[:, None, None]
    f[..., :3] = rgb * (1 - lime) + ((rgb * .78 + g * .22) * np.array([1.08, .99, 1.0])) * lime
    return f.clip(0, 255).astype("uint8")

def bank(tex, tint, top, seed):
    """An extra plain bank made from a landscape's own empty paper."""
    h, w = 700, W; strip = tex[760:1010, :, :3]; reps = np.concatenate([strip, strip[::-1]] * 2)[:h]
    edge = 40 + 26 * np.sin(np.arange(w) / 260 + seed) + noise(w, seed, 90, 22) + noise(w, seed + 5, 4, 2.5)
    y = np.arange(h)[:, None]; d = y - edge[None, :]
    rgb = np.clip(reps * np.array(tint), 0, 255); rim = np.clip(1 - np.abs(d - 4) / 5, 0, 1)[..., None] * .7
    rgb = rgb * (1 - rim) + np.array([222, 216, 150]) * rim
    return np.dstack([rgb, np.clip(d, 0, 1) * 255]).astype("uint8"), (edge[0], 170, edge[-1], 170)

def place(a, scale, top):
    im = Image.fromarray(a); im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    c = Image.new("RGBA", (W, H)); c.paste(im, ((W - im.width) // 2, top)); return c

def shadowed(layer):
    """Soft contact shadow behind the layer, up and to the right, onto whatever is behind it."""
    a = layer.getchannel("A"); s = Image.new("L", (W, H)); s.paste(a, (5, -7))
    s = s.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * .42))
    out = Image.new("RGBA", (W, H), (40, 36, 12, 0)); out.putalpha(s); out.alpha_composite(layer); return out

def build():
    out = {}
    for name, (scale, top, rows, seed) in LAYERS.items():
        src = load(name)
        if name == "orchard": src = soften(src)
        img = place(tear(src[:rows], seed, name == "flowerbeds", SHOULDERS[name]), scale, top)
        if name == "orchard":
            backs = []
            for t, tint, sd in ((1075, (.94, .92, .98), 3), (1230, (.84, .84, .88), 8)):
                tex, corners = bank(src, tint, t, sd)
                backs.append(shadowed(place(tear(tex, sd, False, corners)[:560], .955, t)))
            back = backs[0]; back.alpha_composite(backs[1]); back.alpha_composite(shadowed(img)); out[name] = back; continue
        out[name] = shadowed(img)
    return out

def save(im, name, heic=False):
    d = DST / f"{name}.imageset"; d.mkdir(parents=True, exist_ok=True)
    f = d / f"{name}.{'heic' if heic else 'png'}"
    if heic:
        with tempfile.NamedTemporaryFile(suffix=".png") as t:
            im.save(t.name); subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "82", t.name, "--out", str(f)], check=True, capture_output=True)
    else: im.save(f, optimize=True)
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f.name, "idiom": "universal"}],
                                                 "info": {"author": "xcode", "version": 1}}, indent=2))
    print(f"{name:22}{im.size} {f.stat().st_size // 1024} KB")

def pieces():
    sheet = Image.fromarray(load("blooms"))
    for name, box, size in [("mini_marigold", (0, 0, 512, 590), 260), ("mini_tulip", (540, 0, 960, 575), 280),
                            ("mini_daisy", (1040, 0, 1536, 590), 270), ("stone", (0, 690, 512, 1000), 200),
                            ("sun", (540, 585, 980, 1000), 300), ("cloud", (1010, 630, 1536, 1000), 320)]:
        c = sheet.crop(box); c = c.crop(c.getchannel("A").point(lambda v: 255 * (v > 60)).getbbox()); k = size / max(c.size)
        save(c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS), f"hill_{name}")

if __name__ == "__main__":
    layers = build()
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", (W, H), (244, 197, 163, 255))
        for l in layers.values(): bg.alpha_composite(l)
        bg.convert("RGB").resize((W // 2, H // 2)).save(sys.argv[1]); sys.exit()
    for n, l in layers.items():
        x0, y0, x1, y1 = l.getbbox(); save(l.crop((0, y0, W, y1)), f"hill_land_{n}", heic=True); print("   canvas y", y0, y1)
    pieces()
