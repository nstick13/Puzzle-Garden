"""Captioned App Store pictures in the app's paper style.

    python3 tools/store_screenshots.py <raw folder> <output folder>

The raw folder is what .agents/skills/app-store-release/scripts/capture.sh makes:
<slot>/{home,hill,whos-who,stats,puzzle,win,garden}.png. Characters are drawn from the app's own art.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ART = Path(__file__).resolve().parent.parent / "Puzzle Garden/Assets.xcassets/Hillside"
WALL, GREEN, CREAM, SHADE = (246, 201, 167), (69, 91, 39), (253, 244, 224), (64, 33, 10)
SLOTS = {"iPhone 6.9": (1320, 2868), "iPhone 6.5": (1284, 2778), "iPad 13": (2064, 2752)}
# stem height, head width, tuck: HillSpecies.build
BUILD = {"marigold": (172, 200, 46), "tulip": (222, 186, 18), "daisy": (196, 204, 56), "rose": (190, 208, 54),
         "hydrangea": (180, 214, 50), "foxglove": (175, 232, 34), "buttercup": (184, 204, 56), "poppy": (200, 216, 54),
         "cornflower": (200, 208, 56), "pear": (184, 214, 94)}

# These screens are a small card in a lot of wall on iPad, so move in on it.
CLOSER = {("iPad 13", "whos-who"): (470, 716, 1594, 1948), ("iPad 13", "win"): (400, 120, 1664, 1650),
          ("iPad 13", "home"): (340, 165, 1724, 1930)}

# file, caption, screen, who stands on it
PAGES = [
    ("01-flowers", "These flowers can't\nstand each other", "puzzle", [("marigold", "look_right"), ("tulip", "look_left"), ("daisy", "delighted")]),
    ("02-grow", "Solve a puzzle,\nwatch them grow", "garden", []),
    ("03-hill", "Fill a whole hill\nwith personalities", "hill", []),
    ("04-neighbors", "Everyone has\nan opinion", "whos-who", []),
    ("05-no-ads", "No ads,\nno lives to lose", "win", []),
    ("06-daily", "A free puzzle,\nevery day", "home", []),
]


def art(name):
    return Image.open(next((ART / f"{name}.imageset").glob(f"{name}.*"))).convert("RGBA")


def shadow(canvas, mask, at, blur, offset, strength):
    pad = blur * 3
    m = Image.new("L", (mask.width + 2 * pad, mask.height + 2 * pad))
    m.paste(mask, (pad, pad))
    m = m.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * strength))
    canvas.paste(Image.new("RGB", m.size, SHADE), (at[0] - pad + offset[0], at[1] - pad + offset[1]), m)


def wall(size):
    w, h = size
    img = Image.new("RGB", size, WALL)
    paper = art("hill_paper").convert("L")
    tile = Image.new("L", size)
    for x in range(0, w, paper.width):
        for y in range(0, h, paper.height):
            tile.paste(paper, (x, y))
    mean = sum(i * n for i, n in enumerate(paper.histogram())) / (paper.width * paper.height)
    fibre = tile.point(lambda v: max(0, min(255, int(251 + (v - mean) * 0.6))))
    img = ImageChops.multiply(img, Image.merge("RGB", [fibre] * 3))
    leaf = art("hill_leaf_shadow")
    leaf = leaf.resize((w, leaf.height * w // leaf.width), Image.LANCZOS)
    a = leaf.getchannel("A").point(lambda v: int(v * 0.3))
    img.paste(Image.new("RGB", leaf.size, (150, 84, 50)), (0, 0), a)
    return img


def character(name, mood, unit):
    """On its stem, feet at the bottom centre. `unit` is pixels per hill unit."""
    stem_h, head_w, tuck = BUILD[name]
    box = Image.new("RGBA", (int(300 * unit), int(470 * unit)))
    stem = art(f"hill_stem_{name}")
    stem = stem.resize((int(stem.width * stem_h * unit / stem.height), int(stem_h * unit)), Image.LANCZOS)
    box.alpha_composite(stem, ((box.width - stem.width) // 2, box.height - stem.height))
    head = art(f"hill_{name}_{mood}")
    s = head_w * unit / max(head.size)
    head = head.resize((int(head.width * s), int(head.height * s)), Image.LANCZOS)
    box.alpha_composite(head, ((box.width - head.width) // 2, box.height - int((stem_h - tuck) * unit) - head.height))
    return box


def lettering(img, text, top, size):
    font = ImageFont.truetype("/System/Library/Fonts/SFNSRounded.ttf", size)
    font.set_variation_by_name("Heavy")
    mask = Image.new("L", img.size)
    ImageDraw.Draw(mask).multiline_text((img.width / 2, top), text, 255, font=font, anchor="ma", align="center", spacing=size * 0.16)
    shadow(img, mask, (0, 0), max(3, size // 26), (size // 26, size // 18), 0.45)
    img.paste(Image.new("RGB", img.size, GREEN), (0, 0), mask)


def board(shot):
    """Just the cream card the puzzle sits on."""
    w, h = shot.size
    # Down the left edge of the card: the longest run of cream is the board.
    x = next(x for x in range(w // 40, w // 2) if near(shot.getpixel((x, h // 2)), CREAM)) + 4
    y0 = y1 = h // 2
    while near(shot.getpixel((x + w // 60, y0)), CREAM) or near(shot.getpixel((x, y0)), CREAM): y0 -= 1
    while near(shot.getpixel((x + w // 60, y1)), CREAM) or near(shot.getpixel((x, y1)), CREAM): y1 += 1
    return shot.crop((x - 4, y0 + 1, w - x + 4, y1))


def near(a, b):
    return all(abs(p - q) < 16 for p, q in zip(a[:3], b))


def panel(img, shot, at, width, border):
    shot = shot.resize((width, shot.height * width // shot.width), Image.LANCZOS)
    r, b = int(width * 0.055), border
    card = Image.new("L", (shot.width + 2 * b, shot.height + 2 * b))
    ImageDraw.Draw(card).rounded_rectangle((0, 0, card.width - 1, card.height - 1), r + b, 255)
    shadow(img, card, (at[0] - b, at[1] - b), width // 50, (width // 70, width // 45), 0.4)
    img.paste(Image.new("RGB", card.size, CREAM), (at[0] - b, at[1] - b), card)
    m = Image.new("L", shot.size)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, shot.width - 1, shot.height - 1), r, 255)
    img.paste(shot, at, m)
    return shot.height


def page(slot, caption, screen, cast, raw):
    w, h = SLOTS[slot]
    pad = slot.startswith("iPad")
    img = wall((w, h))
    size = int(w * (0.075 if pad else 0.096))
    lettering(img, caption, int(h * (0.045 if pad else 0.055)), size)
    shot = Image.open(raw / slot / f"{screen}.png").convert("RGB")
    assert shot.size == (w, h), (slot, screen, shot.size)
    if screen == "puzzle":
        shot = board(shot)
        pw = int(w * (0.62 if pad else 0.88))
        top = int(h * (0.45 if pad else 0.47))
        panel(img, shot, ((w - pw) // 2, top), pw, 0)
        unit = w * (0.62 if pad else 0.88) / 860
        step = pw / len(cast)
        for i, (name, mood) in enumerate(cast):
            c = character(name, mood, unit * 1.25)
            at = (int((w - pw) / 2 + step * (i + 0.5) - c.width / 2), top - c.height + int(10 * unit))
            shadow(img, c.getchannel("A"), at, int(9 * unit), (int(14 * unit), int(9 * unit)), 0.3)
            img.paste(c, at, c)
    else:
        # Below the status bar, running off the bottom of the picture.
        shot = shot.crop(CLOSER.get((slot, screen), (0, int(h * (0.022 if pad else 0.062)), w, h)))
        pw = int(w * (0.80 if pad else 0.84))
        panel(img, shot, ((w - pw) // 2, int(h * (0.215 if pad else 0.21))), pw, w // 75)
    return img


if __name__ == "__main__":
    raw, out = map(Path, sys.argv[1:3])
    for slot in SLOTS:
        if not (raw / slot).exists(): continue
        (out / slot).mkdir(parents=True, exist_ok=True)
        for name, caption, screen, cast in PAGES:
            page(slot, caption, screen, cast, raw).save(out / slot / f"{name}.png")
        print(slot, len(PAGES))
