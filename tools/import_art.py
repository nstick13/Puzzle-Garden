#!/usr/bin/env python3
"""Import curated art from art-staging/ into the Xcode asset catalog.

Part of the pipeline in ART_PIPELINE.md. Takes the PNGs a human curated out of an
image generator, and does the mechanical part: validates transparency, trims empty
borders, slices 3-stage plant sheets into seed/growing/complete, downscales to
sane render sizes, and writes single-scale .imagesets under Assets.xcassets/Garden/.

Usage:
  python3 tools/import_art.py             # import everything in art-staging/
  python3 tools/import_art.py --dry-run   # report what would happen, write nothing

Accepted filenames (see the manifest in ART_PIPELINE.md):
  <area>_layer_<name>.png                 scenery band
  <area>_plant_<name>_sheet.png           3-stage sheet -> auto-sliced
  <area>_plant_<name>_<seed|growing|complete>.png
  <area>_decor_<name>.png                 placeable decor
Files starting with "_" (e.g. _style_anchor.png) are ignored.
"""

import argparse
import json
import re
import shutil
import sys
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parent.parent
STAGING = REPO / "art-staging"
XCASSETS = REPO / "Puzzle Garden" / "Assets.xcassets"

# Max output pixel size (longest edge). Painted art downscales well; these leave
# ~2x headroom over the largest on-screen render so zoom stays crisp.
MAX_PX = {"plant": 384, "decor": 512, "layer": 2048, "vignette": 768}
TRIM_PAD = 6          # transparent padding kept around trimmed cutouts
ALPHA_NOISE = 8       # alpha <= this counts as "empty" when trimming/slicing
STATES = ("seed", "growing", "complete")

NAME_RE = re.compile(
    r"^(?P<area>[a-z]+)_(?P<kind>layer|plant|decor|vignette)_(?P<rest>[a-z0-9_]+)$"
)


def fail(msg):
    print(f"  ✗ {msg}")
    return None


def parse_name(stem):
    m = NAME_RE.match(stem)
    if not m:
        return None
    area, kind, rest = m.group("area"), m.group("kind"), m.group("rest")
    state = None
    if kind == "plant":
        base, _, tail = rest.rpartition("_")
        if tail == "sheet":
            state = "sheet"
            rest = base
        elif tail in STATES:
            state = tail
            rest = base
        else:
            return None  # plants must be a _sheet or an explicit state
    return {"area": area, "kind": kind, "name": rest, "state": state}


def is_cutout(info):
    """Everything except ground planes must have a transparent background."""
    return not (info["kind"] == "layer" and info["name"] == "ground")


def has_transparent_corners(img):
    a = img.getchannel("A")
    w, h = img.size
    return all(
        a.getpixel(p) <= ALPHA_NOISE
        for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    )


def trim(img):
    """Crop to the alpha bounding box, keeping a small uniform pad."""
    bbox = img.getchannel("A").point(lambda a: 255 if a > ALPHA_NOISE else 0).getbbox()
    if bbox is None:
        return None
    left, top, right, bottom = bbox
    return img.crop((
        max(0, left - TRIM_PAD), max(0, top - TRIM_PAD),
        min(img.width, right + TRIM_PAD), min(img.height, bottom + TRIM_PAD),
    ))


def slice_sheet(img):
    """Split a 3-stage sheet into per-stage images at transparent column gaps."""
    a = img.getchannel("A")
    w, h = img.size
    # A column is "occupied" if any pixel in it has meaningful alpha.
    col_max = [max(a.getpixel((x, y)) for y in range(0, h, 4)) for x in range(w)]
    runs, start = [], None
    for x, v in enumerate(col_max + [0]):
        occupied = v > ALPHA_NOISE
        if occupied and start is None:
            start = x
        elif not occupied and start is not None:
            runs.append((start, x))
            start = None
    # Drop slivers of stray pixels (dust from generation).
    runs = [r for r in runs if r[1] - r[0] > w * 0.02]
    if len(runs) != 3:
        return None
    return [trim(img.crop((s, 0, e, h))) for s, e in runs]


def downscale(img, max_px):
    if max(img.size) <= max_px:
        return img
    ratio = max_px / max(img.size)
    return img.resize(
        (round(img.width * ratio), round(img.height * ratio)), Image.LANCZOS
    )


def ensure_group(folder):
    folder.mkdir(parents=True, exist_ok=True)
    meta = folder / "Contents.json"
    if not meta.exists():
        meta.write_text(json.dumps({"info": {"author": "xcode", "version": 1}},
                                   indent=2) + "\n")


def write_imageset(img, asset_name, area, dry):
    """Write a universal single-scale imageset; returns its catalog path."""
    group = XCASSETS / "Garden" / area.capitalize()
    imageset = group / f"{asset_name}.imageset"
    if not dry:
        ensure_group(XCASSETS / "Garden")
        ensure_group(group)
        imageset.mkdir(exist_ok=True)
        img.save(imageset / f"{asset_name}.png")
        (imageset / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"{asset_name}.png", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
        }, indent=2) + "\n")
    return f"Garden/{area.capitalize()}/{asset_name} ({img.width}×{img.height})"


def process(path, dry):
    info = parse_name(path.stem)
    if info is None:
        return fail(f"{path.name}: unrecognized name — see ART_PIPELINE.md naming")

    img = Image.open(path).convert("RGBA")
    if is_cutout(info) and not has_transparent_corners(img):
        return fail(f"{path.name}: background is not transparent — "
                    "regenerate with a transparent background or remove it first")

    max_px = MAX_PX[info["kind"]]
    prefix = f"{info['area']}_{info['kind']}_{info['name']}"
    written = []

    if info["state"] == "sheet":
        slices = slice_sheet(img)
        if slices is None or any(s is None for s in slices):
            return fail(f"{path.name}: couldn't find exactly 3 stages in the sheet — "
                        "save the stages as three files (_seed/_growing/_complete) instead")
        for state, part in zip(STATES, slices):
            part = downscale(part, max_px)
            written.append(write_imageset(part, f"{prefix}_{state}", info["area"], dry))
    else:
        out = trim(img) if is_cutout(info) else img
        if out is None:
            return fail(f"{path.name}: image is fully transparent")
        out = downscale(out, max_px)
        name = prefix + (f"_{info['state']}" if info["state"] else "")
        written.append(write_imageset(out, name, info["area"], dry))

    for w in written:
        print(f"  ✓ {w}")
    return written


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--dry-run", action="store_true", help="report only, write nothing")
    ap.add_argument("--staging", type=Path, default=STAGING)
    args = ap.parse_args()

    pngs = sorted(p for p in args.staging.glob("*.png") if not p.name.startswith("_"))
    if not pngs:
        print(f"Nothing to import in {args.staging}/")
        return 0

    dest = XCASSETS.relative_to(REPO) if XCASSETS.is_relative_to(REPO) else XCASSETS
    print(f"{'DRY RUN — ' if args.dry_run else ''}importing {len(pngs)} file(s) "
          f"→ {dest}/Garden/\n")
    ok = bad = 0
    done_dir = args.staging / "imported"
    for path in pngs:
        print(path.name)
        if process(path, args.dry_run):
            ok += 1
            if not args.dry_run:
                done_dir.mkdir(exist_ok=True)
                shutil.move(str(path), done_dir / path.name)
        else:
            bad += 1

    print(f"\n{ok} imported, {bad} rejected"
          + (" (dry run — nothing written)" if args.dry_run else ""))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
