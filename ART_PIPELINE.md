# Art Pipeline — generating, curating, and importing the v2 garden art

Companion to `ILLUSTRATION.md` (the style contract). This doc is the *workflow*: how art
gets generated, who does what, and the exact handoff so assets flow into the app with
zero manual Xcode fiddling.

**Division of labor**
- **You** are the art director: paste prompts into the image tool, generate, curate
  ruthlessly, save keepers with the manifest filename.
- **Claude** writes/maintains prompts + this manifest, runs the importer, wires assets
  into views, and screenshots the result on the simulator for review.

---

## 1. Tools

**Primary: ChatGPT image generation (GPT Image).** Three reasons it fits this pipeline:
native **transparent backgrounds** (ask for it explicitly), **reference-image edits**
("same flower, now as a seedling" keeps silhouettes locked), and conversational
iteration. **Backup: Midjourney with `--sref <style anchor URL>`** — strongest painterly
consistency, best for the big scenery bands; needs background removal for cutouts.

Generate **large** (1024px+ per object; 2048px wide for scenery bands). The importer
downscales — painted texture survives downscaling, never upscaling.

## 2. Step zero: the style anchor (do this once, first)

Generate ONE hero image and treat it as law. Every later generation gets it attached as
a reference image (or `--sref` in Midjourney). When a batch drifts off-style, re-attach
the anchor and regenerate — don't hand-fix drift.

> **STYLE ANCHOR PROMPT**
> A cozy storybook wildflower meadow garden scene, children's picture-book illustration
> with soft gouache texture. Flat shapes with gentle 2.5D interior shading, organic
> rounded silhouettes, warm dark-brown outlines (#4D3824, never black) with rounded
> ends. Single soft contact shadows, light from the upper left. Palette: warm cream
> #F7F2E6, muted greens around #639922, soft pink #D4537E, warm amber #BA7517. Rolling
> hills, a few simple trees, wildflowers, a small wooden bench. Minimal detail, calm,
> warm, gentle. No text, no people, no animals, no watermark.

Save the keeper as `art-staging/_style_anchor.png` (the importer ignores `_`-prefixed
files; it's kept for reference only).

## 3. Master style prefix (paste before EVERY asset prompt)

> Cozy storybook children's-book illustration, soft gouache texture, flat with gentle
> 2.5D shading, organic rounded shapes, warm dark-brown outlines (#4D3824, never black)
> with rounded ends, single soft contact shadow with light from the upper left, muted
> natural palette (greens #639922, pink #D4537E, amber #BA7517) on transparent
> background, minimal detail, calm and warm. No text, no watermark, no people.
> Match the attached style reference exactly.

## 4. Generation rules

1. **Plants = one 3-stage sheet per plant.** Ask for all three growth states in a single
   image, left to right, with clear transparent gaps between them. Generating them
   together locks the silhouette family for free. The importer auto-slices the sheet
   into `_seed` / `_growing` / `_complete` by finding the transparent gaps.
2. **Transparent background** for everything except the ground plane. If the corners of
   a download aren't transparent, regenerate or remove the background before staging —
   the importer will refuse opaque cutouts.
3. **One object per image** for décor. No cast environment, only the contact shadow.
4. **Scenery bands are wide strips** meant to layer: transparent above their skyline so
   the procedural time-of-day sky shows through behind them. (The sky is never an asset
   — it's runtime, so day/night works.)
5. Never accept baked-in text, glows, or backgrounds behind cutouts.

## 5. Curation gate (expect to keep ~1 in 3–5)

Run every candidate through `ILLUSTRATION.md` §7 plus these two fast tests:

- **The 48pt test:** zoom the image way out (or squint hard). If you can't instantly name
  the subject at thumbnail size, reject.
- **The lineup test:** put the candidate next to the style anchor and two already-accepted
  assets. If it's obviously the "new kid," reject — consistency beats individual beauty.

Reject without mercy; regeneration is nearly free, and one off-style asset drags the
whole scene back to "AI-looking."

## 6. Handoff loop

1. Generate → curate → save the keeper into **`art-staging/`** (repo root) using the
   **exact filename from the manifest** below.
2. Run `python3 tools/import_art.py` (or just tell Claude "import the staging art").
   The importer trims, downscales, slices plant sheets, and writes `.imageset`s into
   `Puzzle Garden/Assets.xcassets/Garden/` — no Xcode clicking.
3. Claude wires anything new into views and posts simulator screenshots for review.
4. Repeat per batch. Small batches (3–5 assets) keep style drift visible early.

`art-staging/` is scratch space — files are consumed on import (moved to
`art-staging/imported/`). Add it to `.gitignore`; the xcassets output is what's committed.

---

## 7. Meadow kit manifest (the pilot area — prove the look here first)

> **Status: ✅ COMPLETE (2026-07-03).** All 12 assets generated, curated, and imported —
> 23 imagesets live in `Assets.xcassets/Garden/Meadow/`. Kept here as the template for the
> remaining area kits. Lesson learned: also add a **"map vignette"** asset (a small painted
> cluster for the zoomed-out parcel tile) to future kits — the procedural map decor clashes
> with painted turf.

### Scenery layers (2048px wide bands, transparent except ground)

| Filename | Prompt (after the master prefix) |
|---|---|
| `meadow_layer_hills.png` | A very wide horizontal band of soft rolling meadow hills in the far distance, two or three overlapping gentle hill shapes in muted hazy greens, a few tiny simplified tree silhouettes on the ridgelines. Fully transparent above the hilltops. Designed to sit behind other artwork as a distant parallax layer. |
| `meadow_layer_treeline.png` | A very wide horizontal band of mid-distance storybook scenery: a loose scattered row of three or four simple round-canopy trees and low shrubs in warm greens, small clusters of wildflowers at their feet. Fully transparent background above and between the trees. A middle parallax layer. |
| `meadow_layer_ground.png` | A very wide horizontal plane of soft meadow grass seen from slightly above, subtle gouache texture, gentle tonal variation between warm greens, occasional tiny grass tufts and 4–5 sparse simple wildflowers. Edge-to-edge fill (no transparency), calm and uncluttered — artwork will sit on top of it. |
| `meadow_layer_fringe.png` | A very wide horizontal foreground fringe of oversized soft grass blades with a few wildflower heads (soft pink and amber) rising among them, as if seen very close. Fully transparent above the blades. Sits in FRONT of other artwork at the bottom of the frame. |

### Plants — 3-stage sheets (5 wildflowers, tier: bloom)

Per-plant prompt template (after the master prefix):

> A {PLANT} in three growth stages side by side on a fully transparent background, with
> clear empty gaps between the stages. Left: a tiny fresh sprout, two small leaves on a
> short stem. Middle: a half-grown plant about 70% of full height with a closed bud and
> partial color. Right: the fully bloomed {PLANT} in full color. All three stages share
> the same silhouette family and stem placement so they read as the SAME plant growing.

| Filename | {PLANT} |
|---|---|
| `meadow_plant_poppy_sheet.png` | common poppy with a soft coral-pink bloom and a warm amber center |
| `meadow_plant_daisy_sheet.png` | oxeye daisy with cream petals and a warm amber center |
| `meadow_plant_cornflower_sheet.png` | cornflower with a muted blue-violet bloom |
| `meadow_plant_buttercup_sheet.png` | buttercup with small glossy warm-amber blooms |
| `meadow_plant_lupine_sheet.png` | lupine with a tall tapered spike of soft pink-violet florets |

(If a sheet won't slice cleanly, you can instead save three separate files:
`meadow_plant_poppy_seed.png`, `..._growing.png`, `..._complete.png`.)

### Décor (single objects, transparent)

| Filename | Prompt (after the master prefix) |
|---|---|
| `meadow_decor_birdbath.png` | A small simple stone birdbath with a shallow bowl of pale blue water, two or three tiny sparkles on the water, soft grey-warm stone. Single object, front three-quarter view. |
| `meadow_decor_lantern.png` | A small garden lantern on a short wooden post, warm amber glass pane glowing gently (soft interior warmth, no glow rays), simple rounded metal cap. Single object. |
| `meadow_decor_bench.png` | A small weathered wooden garden bench with rounded edges and warm honey-brown planks. Single object, front three-quarter view. |

### Stays procedural (do NOT generate)

Sky + sun/moon (time-of-day is runtime), particles (petals, fireflies, pollen), the cat,
wilt effects, and all UI chrome. These are code so they can animate and re-tint.

---

## 8. After the Meadow

Once the Meadow kit passes on-device review, each remaining area (Flowerbeds, Orchard,
Lily Pond) is the same manifest shape with a themed plant list + scenery band set —
roughly 12 generations per area at the same filenames pattern
(`orchard_plant_apple_sheet.png`, …). Claude drafts each manifest; the loop is identical.

---

## 9. Specimen kit manifest (roadmap 2026-07-04 #4 — the paid keystone)

One grand flowering tree per area, offered only on 7×7+ wins (`.specimen` tier). These
must read as a different CLASS of plant: taller, wider, presence — a bed with one of
these in it looks unmistakably like a big-puzzle garden. Free players see them as
Herbarium silhouettes automatically once wired.

Same loop as §7: generate → curate → stage → "import the staging art". Claude then
points each area's `.specimen` pool at the new species and bumps their render size.

### Specimen plants — 3-stage sheets (tier: specimen)

Per-plant prompt template (after the master prefix) — note the tree-scale stages:

> A {TREE} in three growth stages side by side on a fully transparent background, with
> clear empty gaps between the stages. Left: a small sapling, thin stem and a few leaves.
> Middle: a young tree about 70% of full height, branching, with closed buds. Right: the
> fully flowering {TREE}, broad and generous, clearly TALLER and GRANDER than a garden
> flower. All three stages share the same silhouette family and trunk placement so they
> read as the SAME tree growing.

| Filename | {TREE} |
|---|---|
| `meadow_plant_hawthorn_sheet.png` | hawthorn tree covered in clusters of soft cream-white blossom |
| `flowerbeds_plant_wisteria_sheet.png` | wisteria tree with cascading soft violet bloom clusters |
| `orchard_plant_magnolia_sheet.png` | magnolia tree with large soft-pink cup blossoms |
| `pond_plant_willow_sheet.png` | weeping willow with gently draping branches and tiny soft catkins |

(Optional second wave, same pattern, when the first four land well: a rowan, a lilac,
an almond blossom, a flowering dogwood.)
