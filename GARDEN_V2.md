# Garden v2 — Living Scene & the Collection Package Pattern

Branch: `v2.0-garden-redesign` (shipped to `main`). Companion: `ILLUSTRATION.md` (art token contract).

> **Status (2026-07-04):** the 2026-06-24 roadmap at the bottom (onboarding deduction page +
> garden world zoom-out areas) is **built**, and the **award-level overhaul is functionally
> complete** — art pipeline + all four painted area kits, painted parallax world, desire loop
> (seed choice / Herbarium / décor), watering-can pacing, garden guide + "?" help, time-of-day
> grade + particles, legacy-art migration, and the player-chosen puzzle marker. See §"2026-07-03
> overhaul" for the item-by-item record. Open threads: per-area horizon bands, bloom/area-unlock
> cinematics, on-device dogfood via TestFlight.

## Why

v1's garden is an **inventory**: a `LazyVGrid` filled left-to-right by index. Every reward
lands in the next identical box, plants never change, there's no goal beyond "more stickers,"
and nothing generalizes to future content. (`Plant.gardenRow/gardenCol` were added in v1 but
the layout ignores them — evidence the spatial idea was always wanted.)

v2 makes the garden a **place that lives and fills in**, and — more importantly — makes the
garden the *first instance of a reusable pattern* so packages (Italian food, aquarium, night
sky) are **data + assets, not new screens**.

---

## The pattern: Scene + Collectible + Set + Skin

Four parts. Every package is the same four; only the data and art change.

| Part | Garden | Italian food (La Cucina) |
|---|---|---|
| **Scene** — a place that visibly fills in | a plot with beds | a trattoria table / pantry |
| **Collectible** — earned per win, tiered by difficulty | herb → flower → tree | staple → ingredient → dish |
| **Set** — finishable group of collectibles → something bigger | a *bed* blooms when full | a *recipe* serves when complete |
| **Skin** — palette, reward verb, copy, ambient | "plant" 🌱, green/pink | "cook/serve" 🍅, coral/amber |

Two engagements the grid lacks, baked in for *all* packages:

1. **Growth over time** — a reward arrives as `.seed`, advances to `.growing`, and reaches
   `.complete` on a later visit. Reason to return tomorrow beyond the streak.
2. **Sets as goals** — a bed of 5 / recipe of 6 is a finishable dopamine chunk. A package
   ships as a *bundle of sets to complete*, which is also the natural unit to sell as IAP.

---

## Data model

Replaces `Plant`. Migration plan below (§Migration) keeps existing saved gardens intact.

```swift
enum CollectibleTier: Int, Codable { case sprig = 1, bloom, specimen }   // maps from GridSize
enum CollectibleState: String, Codable { case seed, growing, complete }

struct Collectible: Codable, Identifiable {
    var id = UUID()
    var packageID: String          // "garden", "cucina"
    var setID: String              // which Set it belongs to (a bed / a recipe)
    var assetBase: String          // e.g. "garden/flower_rose" → +"_seed/_growing/_complete"
    var tier: CollectibleTier
    var state: CollectibleState
    var slot: Int                  // position within its set's scene (replaces row/col)
    var earnedDate: String
    var fromDaily: Bool
}

struct CollectibleSet: Codable, Identifiable {       // a bed / a recipe
    var id: String
    var displayName: String        // "Wildflower bed", "Cacio e pepe"
    var capacity: Int              // 5, 6…
    var members: [Collectible]     // filled as you earn
    var isComplete: Bool { members.filter { $0.state == .complete }.count >= capacity }
}

// Package = static descriptor (the Skin), authored once, drives a generic SceneView.
protocol CollectionPackage {
    var id: String { get }
    var displayName: String { get }       // "My garden", "La cucina"
    var rewardVerb: String { get }        // "Planted", "Served"
    var palette: PackagePalette { get }   // accent ramp + stage tint (see ILLUSTRATION.md)
    var sets: [SetTemplate] { get }       // ordered sets the player fills
    var ambient: AmbientConfig { get }    // sun + breeze + critter (see §Ambient)
}
```

`PlayerData` gains `collections: [String: [CollectibleSet]]` keyed by packageID. `awardPlant`
becomes `award(into: activePackage)` — drop the new collectible into the first non-full set,
as `.seed`; a daily-tick advances states toward `.complete`.

### State progression (the "come back tomorrow")
- On award → `.seed`.
- On the **next calendar day the app opens** → each `.seed` → `.growing`, each `.growing` →
  `.complete` (drive off `lastPlayedDate`, which already exists). One step per day so a fresh
  reward is always visibly "young" and blooms on a return visit.
- When a set hits `isComplete` → one-time celebration (sparkle + haptic + the set's "served/
  bloomed" hero state). This is the payoff moment.

### Wilting (lapse mechanic) — gentle, never punishing
If the player stops returning, the scene shows it — a soft "the garden misses you" rather than
loss. **Cozy app rule: wilting is fully reversible and destroys no progress.** (Project memory:
the hint engine was pulled for *scolding* — wilting must never scold.)

- **Trigger:** `daysSinceLastPlayed = today − lastPlayedDate` (both already tracked). At
  **≥5 days**, the package enters a `wilted` presentation. One threshold to start; optionally a
  second deeper droop at ~10 days. No notification nagging unless the user opted into reminders.
- **Wilting is a presentation layer, NOT a new growth state.** Each collectible keeps its real
  `state` (`seed/growing/complete`) and `slot` untouched. A package-level `isWilted` flag (derived,
  not persisted) drives a uniform visual modifier — see below. So nothing is "lost": a fully
  bloomed bed that wilts is still a bloomed bed underneath.
- **Recovery = the next solve.** Playing again clears the lapse: collectibles "perk up" with a
  quick water/revive animation (droop → upright, desaturate → full color) and the ambient sun
  brightens. The reward for coming back is seeing the garden spring back, plus the day's new
  collectible. Frame copy warmly: "Welcome back — your garden perked right up."
- **Ambient ties in:** while wilted, the breeze leaves thin out / drift slower and the cat curls
  up asleep instead of wandering; revival wakes it. Reinforces the mood without text.

Implementation: add `daysSinceLastPlayed` + `isWilted` (`>= wiltThresholdDays`) as computed
properties on the package; gate the wilt modifier on it. The revive animation fires once on the
solve that clears the lapse (use the existing `onWin` closure pattern, not `.onChange`).

---

## Scene & layout

`SceneView(package:)` is the generic renderer. Per package it stacks **set stages** (a bed,
a shelf, a table) in a `ScrollView`. Each stage:

- a rounded `--soil`-family container (no outer border, matching v1's cozy look);
- `capacity` plots laid out in the stage; filled plots render the collectible at its `state`
  art, empty plots render a dashed hole;
- header: set name + `x / capacity` progress;
- **tap a plot to rearrange** within the set (this is what `slot` is for) — light agency,
  no fail state.

Active set = first incomplete set; completed sets stay visible above as a filling scene.

---

## Ambient life (the part that makes it feel alive)

Decorative only — never encodes information; all of it respects `Reduce Motion` (falls back
to a static mid-state). Config per package via `AmbientConfig`.

1. **Sun by system time.** A sun/moon element whose **position and tint track the device
   clock**: low-warm at dawn (right), high-bright midday (center), amber low at dusk (left),
   a moon + cooler stage tint at night. Compute an `0…1` daylight phase from `Date()` +
   `Calendar` once on appear and on `scenePhase` → `.active`; animate position over the arc.
   Drives a subtle stage tint so the garden *feels* like the current time of day.
2. **Breeze leaves.** 2–4 small leaf sprites drift across on a slow looped path (`TimelineView`
   + `.animation`, 6–10s, random offsets), gentle sway. Tier-matched leaf art per package
   (leaves for garden; could be steam/flour wisps for cucina).
3. **Wandering critter.** The cat ambles between plots on a slow timer, pausing to sit
   (ties to the Meowdoku/cats ASO angle in project memory). Per-package critter is swappable
   via `AmbientConfig` (cat for garden; e.g. a mouse/sparrow for cucina).

Implementation note: use `TimelineView(.animation)` for continuous ambient motion so it's
driven by the render loop, not `Timer`; keep the per-package config declarative so a new
package just supplies sprites + a critter, no new animation code. Follow project memory:
`@Observable` models must NOT call `withAnimation` internally — put `.animation(_, value:)`
on the view side.

---

## Italian food (La Cucina) — proof the pattern holds

Same `SceneView`, different descriptor:
- **Scene:** a trattoria — stages are a pantry shelf (staples) and a served table (dishes).
- **Collectibles:** tier1 staples (garlic, basil) → tier2 ingredients (tomato, cheese) →
  tier3 dishes (pasta, pizza) — assets per `ILLUSTRATION.md` coral/amber ramp.
- **Sets = recipes:** "Cacio e pepe" needs its 6 ingredients; completing it *serves the dish*
  (the hero `.complete` payoff).
- **Skin:** verb "Served", terracotta stage tint, breeze = steam wisps, critter = a sparrow.
- **Commerce:** ships as a **second IAP** — mirrors the existing "10×10 as a separate premium
  drop" model in project memory. Garden stays the free retention core.

---

## Migration (don't break existing gardens)

`PlayerDataStore` currently persists `garden: [Plant]`. Plan:
1. Bump store with `collections: [String: [CollectibleSet]]`; keep decoding legacy `garden`.
2. On first v2 launch, if `collections` is empty and `garden` is non-empty: wrap legacy plants
   into a single `garden` package, all as `.complete`, chunked into beds of 5 by earn order
   (preserving `assetName`/`emoji` fallback). Old plants therefore appear as a finished,
   bloomed garden — no loss, instant "look how much you grew."
3. Keep the legacy `garden` array written for one version as a rollback safety net.

Note: this is additive to save format; verify decode of a real v1 save before shipping.

---

## Build order (after these docs)

1. Data layer: `Collectible`/`CollectibleSet`/`CollectionPackage` + `GardenPackage` descriptor
   + migration, behind the existing `PlayerData` API.
2. `SceneView` + `SetStageView` + `CollectibleView` (3 states) with placeholder art.
3. Ambient system (`AmbientConfig`, sun-by-time, breeze, cat) — feel it on device.
4. Real garden art per `ILLUSTRATION.md` (derive seed/growing from existing complete SVGs).
5. Wire awards + daily growth tick; set-complete celebration.
6. Stub `CucinaPackage` to prove the descriptor swap, then gate behind its IAP.

---

# 2026-07-03 overhaul — "award-level" UX & visuals (IN PROGRESS)

User verdict on the shipped v2 garden: structure right, execution short of award-level on four
axes — art fidelity (procedural shapes), map-feels-like-menu, nothing-to-want (no choice),
static/no-magic. Decisions (2026-07-03): **AI-generated hand-curated art** (`ART_PIPELINE.md`),
**seed choice + placeable décor** for agency, **full render-layer replacement** keeping the
plant→bed→area→world structure and camera.

## Done (uncommitted as of 2026-07-03)

1. **Art pipeline:** `ART_PIPELINE.md` (workflow, style prefix, curation gates, per-asset
   prompts) + `tools/import_art.py` (validate → trim → auto-slice 3-stage sheets → downscale →
   imagesets). Staging in gitignored `art-staging/`; style anchor kept at
   `art-staging/_style_anchor.png`. Generation runs in separate ChatGPT-driving sessions.
2. **Meadow kit** (pilot area) imported: 23 imagesets in `Assets.xcassets/Garden/Meadow/` —
   layers `hills/treeline/ground/fringe`, plants poppy/daisy/cornflower/buttercup/lupine
   ×3 states, décor birdbath/lantern/bench.
3. **Stateful art rendering:** `Collectible.hasStatefulArt` + `stateAssetName` (Collection.swift);
   `CollectibleView` renders per-state painted art with its own scale ramp (GardenView.swift);
   Meadow area pools now draw from `MeadowArt.plants` at every tier.
4. **Painted world:** tiled painted turf (`WorldGround`, mirror-tiled for seamless edges),
   painted parcel islands with a 0.30 area-tint wash, and screen-space parallax layers in
   `GardenWorldView.swift` — `paintedHorizon` (time-of-day sky band + sun/moon + hills 0.05× +
   treeline 0.12× pan factors; slides away on focus) and `fringeLayer` (foreground grass, 0.30×,
   ducks when a parcel is focused). `horizonReserve` shrinks overview zoom so the map sits below
   the horizon. Verified on simulator (overview + focused Meadow).

## Next up (priority order — merged with beta-tester feedback 2026-07-03)

1. ✅ **Quick wins (DONE 2026-07-03):** restart/clear-board button (header ↺ + confirm dialog;
   timer keeps counting so restarts can't farm PBs); "New personal best!" trophy banner in the
   win overlay (only fires on *beating* an existing best — first solve sets the bar quietly);
   per-area bed-name pools (`GardenArea.bedNames`, auto-renames existing saves via
   `refreshBedNames`); sun y-floor keeps it clear of the Dynamic Island.
2. ✅ **Never lose a game in progress (DONE 2026-07-03, user-verified).** `GameSession`
   singleton owns the live `GameState`; Home shows a Resume card (with paused time), Today's
   Puzzle resumes an underway daily instead of resetting, win dismissal ends the session, and
   stale dailies from a previous day are never offered. Checking your garden mid-solve is free.
3. ✅ **Desire loop (DONE 2026-07-04):** post-win **seed choice** (`SeedOffer`/`SeedOption` in
   Collection.swift, `makeSeedOffer`/`plantSeed` in PlayerData, `SeedOfferView` in
   Views/Game/SeedChoiceView.swift — 3 species from the bed being filled, golden option with
   pulsing shimmer; a PB sets `rareGuaranteed` so the golden seed is guaranteed in the next
   offer; golden plants keep a gold glow + sparkle in the garden and a gold star in the
   Herbarium). **Herbarium** (Views/Garden/HerbariumView.swift, book button in the garden HUD:
   per-area grids, earned = painted, unearned = desaturated silhouette + "???", décor row,
   found-count). **Décor placement** (`DecorItem` persisted in PlayerData; one piece per bloomed
   bed in pool order via `reconcileDecorAwards`; basket button on the focused parcel places the
   next piece; drag to move — clamped to the parcel — double-tap returns it to the basket).
   Unchosen offers are never lost: dismissing the win overlay plants one at random
   (`resolvePendingSeedOffer`). No currency.
4. ✅ **Garden onboarding + persistent help (DONE 2026-07-04):** `GardenGuideView` — 4 beats over
   the live scene (solve→seed choice, daily growth, golden/watering-can, décor+Herbarium+marker
   +warm wilting note), fires on first garden open (`hasSeenGardenGuide`) and stays available
   from the "?" HUD button at overview zoom.
5. ✅ **Watering-can pacing (DONE 2026-07-04):** `advanceWateringCan` in PlayerData — first win
   of the day = instant seed choice; then a 3-win meter, then 5 (capped), persisted
   (`wateringDate/winsToday/meterFill/meterGoal`). Golden odds rise 5%/same-day win from a 10%
   base (cap 50%). `WateringCanMeter` in the win overlay: "Your garden is well watered 🌿 —
   next seed choice: N more wins" — never energy-system copy; play stays unlimited.
6. ✅ **Hard mode (DONE 2026-07-03):** "Thorns mode" toggle in Settings › Challenge — hides all
   solution-based feedback (wrong-✗, shake, correct-pop; placement sound is identical either
   way so audio can't leak correctness). Generation fairness untouched. Also shipped in this
   batch: spoiler-free daily share text (time + streak, no grid — HANDOFF backlog #1) and a
   turf-seam softening wash on WorldGround.
7. ✅ **Pause delight (DONE 2026-07-04):** the cat naps ("z z") perched on Home's Resume card
   until you pick the puzzle back up.
8. ✅ **Light & moments (DONE 2026-07-04, first pass):** scene-wide time-of-day grade
   (`SkyModel.gradeColor/gradeOpacity`, multiply wash over all garden layers in
   `GardenWorldView.lightGrade`); `ParticleLayer` — pollen motes at dawn/day, blinking
   fireflies at dusk/night (Reduce-Motion-safe); planting moment = animated seed-choice →
   "Planted!" confirmation in the win overlay. **Remaining from this line:** choreographed
   in-garden bloom / area-unlock cinematics (beyond the existing sparkle burst).
9. ✅ **Remaining area kits (DONE 2026-07-04):** Flowerbeds/Orchard/Pond painted kits imported
   and wired — per-area grounds on parcels, map vignettes on all four tiles (procedural sprites
   gone), all areas award painted stateful plants. Kits were Cowork-generated (regular ChatGPT
   chat one-per-asset; agent-mode zip attempt FAILED — can't produce per-file transparent PNGs).
   ✅ Legacy-art plants migrated (2026-07-04): `migrateLegacyArt` in PlayerData swaps every
   non-stateful collectible (v1 `Plants/*` SVGs / emoji-only) for a painted species from its
   bed's owning area, deterministic off the collectible id — the whole garden is on painted art.
   Still remaining from this line: per-area horizon bands are deliberately unbuilt (world
   horizon is global/meadow until a focused-scene swap exists).
10. ✅ **Choose your winning plant (user request, DONE 2026-07-04):** the marker placed on
   puzzle cells is player-chosen. `PuzzleMarker` (CellView.swift) parses
   `@AppStorage("winningMarker")` — `emoji:🌿` (default) or `asset:<speciesBase>` (renders the
   painted `_complete` art at cell size). Picked in the **Herbarium**: tap any discovered plant
   (or an emoji chip) to make it your winning plant; the current pick shows a checkmark +
   preview. Ties collection-hunting directly to the puzzle board.

Tester question answered by design (no backlog item): plants grow to a fixed `.complete` state
(three authored stages) — long-term "aging" flavor could ride a future light-&-moments pass.

---

# Roadmap 2026-07-04 — pacing tune, endgame, commerce (user + Claude design session)

**Framing:** the puzzle is the game; the garden is the diary of your play. Every mechanic is
tested against: *does this make tomorrow's visit better, or let you skip tomorrow?* The
calendar growth gate is the retention hook — nothing may bypass it wholesale.

**Pacing math (as built):** 60 plots (4 areas × 3 beds × 5). Free daily-only ≈ 1 seed/day →
~2 months to fill (good arc). Paid casual (3 wins/day) ≈ **also** 1 seed/day because the meter
zeroes at midnight (bug → item 1). Power user (20 wins/day) ≈ 5 seeds/day → ~12 days → endgame
cliff (items 4–7). Species are front-loaded: 5 species per 15-plot area means ~⅔ of planting
is duplicates — acceptable (composition + goldens carry it); widen species per area as free
content drops post-launch, NOT by resizing the garden.

## Pacing tune (small, build first — one commit) — **BUILT 2026-07-04**

Items 1–3 shipped in one commit. #1: `advanceWateringCan` no longer zeroes `meterFill` on
rollover (goal escalation still resets to 3). #2: daily offers front a Herbarium-undiscovered
species. #3: overflow wins set `waterCanReady`; a blue can button on the focused parcel arms
one tap-to-water (one plant / one step / once per day, `waterCollectible`). Bonus (user ask,
same session): the Free Play win overlay grew a grid-size chip next to "Next Puzzle" — change
sizes without a trip Home.

1. **Watering-can carryover.** As a paying casual (2–4 wins/day), I want meter progress to
   survive overnight, so every win moves my garden and paying visibly outpaces free play.
   *Stop zeroing `meterFill` on day rollover; goal escalation stays per-day. Free daily-only
   pace unchanged.*
2. **Daily discovery seed.** As a free daily player, I want the daily's offer to always
   include an undiscovered species, so every day gives collection progress. *Herbarium-aware
   dedupe when composing the daily win's offer; normal picks once the area is fully discovered.*
3. **Morning watering ritual.** As an invested player, I want to water ONE plant of my choice
   per day to advance it one step, so opening the garden is a small daily ritual with a real
   decision. *Overflow wins fill the can; strictly one plant / one step / once per calendar
   day. Never purchasable, never stacked. (Rejected: water as accumulating resource /
   growth-skipping — kills the calendar gate, smells like an energy system.)*
   *(Also rejected: "finished plant grants a seed" — rewards flow one direction, puzzles → garden.)*

## Endgame (the paid garden story: taller, shinier, longer)

4. **Specimen flora — "bigger puzzles grow grander plants."** As a Full Access player, I want
   7×7+ wins to offer specimen species (flowering trees with presence) small grids never grow,
   so my garden looks *different*, not just fuller. As a free player, I want to see specimen
   silhouettes in the Herbarium, so I know what bigger puzzles grow before I buy. *Tier
   plumbing (`CollectibleTier`) already exists end-to-end — the painted pools flattened it;
   needs 1–2 specimen species art per area, pooled at `.specimen` only. Daily is 5×5, so
   specimens are de-facto Full Access flora without ever selling a seed. This is the paid
   keystone — as built today, paying = same garden faster, which just reaches the cliff sooner.*
5. **Golden herbarium page.** As a collector, I want a visible gold-completion page, so golden
   seeds are a tracked long-arc chase, not a lucky accident. — **BUILT 2026-07-04:** "Golden
   pages" card atop the Herbarium (overall gold bar + per-area tallies).
6. **Seasons.** As a player who filled the garden, I want the world to archive as a keepsake
   album and reopen with seasonal palette variants, so finishing is a milestone, not an ending.
   *Palette-variant art via the existing pipeline; album = snapshot gallery of past seasons.
   This is the content treadmill.*
7. **Mastery track.** As a power solver, I want time medals, flawless badges, and Thorns
   recognition, so heavy play has a pride axis that doesn't inflate the garden. — **BUILT
   2026-07-04:** time medals derived from best times (thresholds in `Mastery.swift`),
   flawless (zero wrong guesses; board-clear doesn't reset the count) and Thorns solve
   counters in Stats, flawless chip on the win overlay. Recognition only — no rewards.
   *(#4 specimen flora: code-side ready to wire; waiting on the specimen art kit —
   manifest in ART_PIPELINE.md §9.)*

## Commerce (one-time only — NEVER sell seeds, water, growth skips, or golden odds)

8. **Collection packages** (La Cucina, Night Sky, Aquarium; $1.99–2.99): fresh scene, species,
   décor, and puzzle markers. The Scene+Collectible+Set+Skin pattern was built for this —
   flagship upsell.
9. **Companion pack:** choose your garden critter (corgi, duck, rabbit…). Pure cosmetic,
   rides `AmbientConfig`.
10. **Area expansions** (Greenhouse, Rock Garden) — small packs or one "Gardener's Almanac"
    upgrade.
11. **10×10 Grandmaster weekly drops** — premium tier, offline generation pipeline (already
    in HANDOFF backlog).

**Build order:** 1→2→3 as one "pacing tune" commit; 4 next (paid keystone, mostly art);
5–7 as they fit; 8–11 as post-launch revenue beats.

---

# Roadmap (designed 2026-06-24, NOT yet built)

## Onboarding: "You never have to guess" — animated deduction page

The current onboarding (`Views/Onboarding/OnboardingView.swift`) has 3 pages: rules (static
`MechanicGrid`), controls (`TapDemoCell`), garden reward. It states the rules but never teaches
the **mental model** — that this is *elimination*, not guessing.

Add a **new animated page, inserted as page index 1** (between rules and controls). Order:
*rules → how to think (new) → controls → garden*. Update the "Get started" gate (currently
`currentPage == 2`) to the new last index (3).

**What it does:** a small board that **solves itself**, narrating the deduction cascade:
1. "Plant one flower." → a flower blooms.
2. "It clears its row, column & every touching square — even corners." → those cells shade with
   a soft shadow/✕ (not a harsh mark; cozy).
3. "Now a plot has one square left — so a flower must go there." → forced cell pulses, blooms.
4. cascade 2–3 more forced placements, then: "Rule out the impossible, and the garden solves
   itself." → board completes, gentle celebration.

**Confirmed copy/promise:** lead line **"You never have to guess."** (user-approved 2026-06-24)
— this single promise converts "looks hard" bounces into a try.

**Build notes:**
- Loop it; captions fade in sync with each beat. Reduce-Motion → static final solved frame + the
  same captions stacked.
- **Make the deduction honest:** drive it from a real `LogicSolver` trace on a *verified* 4×4 so
  every "forced" step is a true deduction. NOTE the existing `MechanicGrid` sample board is NOT
  region-valid (two flowers share a region, one region has none) — use a fresh verified board.
- Reuse the v2 garden visual language (region beds, flowers, soft-shadow "ruled out").

## The garden world: zoom-out areas (progression hierarchy)

Replaces the infinite single-column scroll with a **world of themed areas** you zoom between.
Solves both "endless list" and "same plants forever."

**Progression hierarchy (4 tiers):**
- **Plant** — 1 win (seed→bloom). Every solve.
- **Bed** — 5 plants → blooms (existing `isComplete` sparkle+haptic). ~every 5 wins. The
  constant small-win drumbeat — keep it.
- **Area** — "a bed of beds", ~3 beds (~15 wins). A themed corner (Orchard, Lily Pond, Meadow…).
  Filling it **unlocks the next area**. This is the slow gate. (User: merge fast bed cadence +
  bigger world via this nesting — "a bed of beds". Tunable constants; ~3 beds/area default.)
- **World** — areas connect on a zoom-out **map**; fills over months (long game).

**Decisions (user, 2026-06-24):**
- **Each area re-themes BOTH flora and scenery** (Orchard = fruit trees, Pond = water flowers,
  Meadow = wildflowers). This is the cure for plant repetition. New collectible art + scenery
  skin per area, kept cohesive by `ILLUSTRATION.md`. Effectively each area is a mini-"skin" —
  reuses the package Skin concept at area granularity.
- **Zoom out / zoom in**, NOT a shelf/inventory (shelf reverts garden→storage; rejected).

**UX:**
- New top level = **world overview/map**: area tiles with status (in bloom ✓ / tending x/N beds /
  locked "fill the herbs to open"), connected by a stone path, fence + sun. Tap an area to zoom in.
- **Zoom transition** (matchedGeometryEffect + scale) from area tile → the existing fenced-bed
  `SceneView` (which becomes the view of ONE area). Pinch-out / back button returns to the map.
- Cat roams the *current* area when zoomed-in; could appear as a tiny dot wandering the map when
  zoomed-out.

**Model implications:**
- `CollectionPackage` gains `areas: [GardenArea]` (id, displayName, icon, bedCount, theme:
  palette + scenery skin + collectible pool).
- Tag each `CollectibleSet` (bed) with its `areaID` (or derive area from bed index).
- Awards fill the **active area's** beds; when an area's beds are all complete, unlock + start the
  next area. Persist unlocked-area state (like `celebratedSetIDs`).
- World view is a new screen; the bed scene renders the focused area's beds.
- `GardenWorldBackground` becomes per-area (each area supplies its scenery skin).

**Suggested sequencing:** onboarding page first (small, self-contained, high-value), then the
world/areas (bigger; needs per-area art + a new navigation layer + model changes).
