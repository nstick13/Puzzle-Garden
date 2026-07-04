import Foundation

// MARK: - Collection Package model (v2)
//
// The reusable spine behind the v2 garden and every future content package
// (Italian food, aquarium, …). See GARDEN_V2.md / ILLUSTRATION.md.
//
//   Scene  = a generic SceneView that renders a package's sets   (step 2)
//   Set    = a finishable group of collectibles (a bed / a recipe) — `CollectibleSet`
//   Item   = one earned reward with a growth state               — `Collectible`
//   Skin   = a `CollectionPackage` descriptor (palette, verb, ambient, naming)
//
// Step 1 ships the model + the garden descriptor + migration, dual-writing
// alongside the legacy `Plant`/`garden` array so nothing visual breaks yet.

/// Visual tier of a collectible, derived from puzzle difficulty.
/// The metaphor changes per package; the "small/common → large/prized" feel is constant.
enum CollectibleTier: Int, Codable {
    case sprig = 1   // 5×5  — herb / pantry staple
    case bloom        // 6×6  — flower / ingredient
    case specimen     // 7×7+ — tree·vine / finished dish

    init(gridSize: GridSize) {
        switch gridSize {
        case .five:                       self = .sprig
        case .six:                        self = .bloom
        case .seven, .eight, .nine:       self = .specimen
        }
    }
}

/// Growth state. Rewards arrive `.seed` and advance one step per calendar day the app opens.
enum CollectibleState: String, Codable, CaseIterable {
    case seed, growing, complete

    /// One step toward fully grown. `.complete` is terminal.
    var advanced: CollectibleState {
        switch self {
        case .seed:                  return .growing
        case .growing, .complete:    return .complete
        }
    }
}

/// One earned reward occupying a slot in a set's scene.
struct Collectible: Codable, Identifiable {
    var id: UUID = UUID()
    var packageID: String
    var setID: String
    /// Asset image-set base name, e.g. "Plants/flower_rose". State art is derived per
    /// ILLUSTRATION.md; for now the base resolves directly (no `_seed`/`_growing` suffix yet).
    var assetBase: String
    /// Emoji fallback for rendering before/without art (mirrors legacy `Plant.emoji`).
    var emoji: String
    var tier: CollectibleTier
    var state: CollectibleState
    /// Position within its set's scene. Replaces the unused `Plant.gardenRow/gardenCol`;
    /// this is what tap-to-rearrange edits.
    var slot: Int
    var earnedDate: String
    var fromDaily: Bool
    /// A golden seed — earned from a personal best or a lucky offer. Same species,
    /// rendered with a golden shimmer; the Herbarium remembers it forever.
    var isRare: Bool = false

    /// Painted v2 art ships per-state imagesets (`<base>_seed/_growing/_complete`,
    /// imported by tools/import_art.py). Legacy v1 art is a single image at `assetBase`.
    var hasStatefulArt: Bool { assetBase.contains("_plant_") }
    /// The imageset to render for the current growth state.
    var stateAssetName: String { hasStatefulArt ? "\(assetBase)_\(state.rawValue)" : assetBase }

    private enum CodingKeys: String, CodingKey {
        case id, packageID, setID, assetBase, emoji, tier, state, slot
        case earnedDate, fromDaily, isRare
    }

    init(id: UUID = UUID(), packageID: String, setID: String, assetBase: String,
         emoji: String, tier: CollectibleTier, state: CollectibleState, slot: Int,
         earnedDate: String, fromDaily: Bool, isRare: Bool = false) {
        self.id = id
        self.packageID = packageID
        self.setID = setID
        self.assetBase = assetBase
        self.emoji = emoji
        self.tier = tier
        self.state = state
        self.slot = slot
        self.earnedDate = earnedDate
        self.fromDaily = fromDaily
        self.isRare = isRare
    }

    /// Tolerant decode: `isRare` was added after v2 shipped saves, so it must default
    /// rather than fail on older files.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id         = try c.decode(UUID.self, forKey: .id)
        packageID  = try c.decode(String.self, forKey: .packageID)
        setID      = try c.decode(String.self, forKey: .setID)
        assetBase  = try c.decode(String.self, forKey: .assetBase)
        emoji      = try c.decode(String.self, forKey: .emoji)
        tier       = try c.decode(CollectibleTier.self, forKey: .tier)
        state      = try c.decode(CollectibleState.self, forKey: .state)
        slot       = try c.decode(Int.self, forKey: .slot)
        earnedDate = try c.decode(String.self, forKey: .earnedDate)
        fromDaily  = try c.decode(Bool.self, forKey: .fromDaily)
        isRare     = try c.decodeIfPresent(Bool.self, forKey: .isRare) ?? false
    }
}

// MARK: - Seed choice (the desire loop)

/// One plantable option in a post-win seed offer. Session-only — never persisted.
struct SeedOption: Identifiable, Equatable {
    let id = UUID()
    /// Painted species base, e.g. "meadow_plant_poppy".
    let assetBase: String
    let emoji: String
    /// Golden variant: shimmer in the offer, kept golden in the garden forever.
    let isRare: Bool
}

/// A post-win "choose a seed" moment: three species from the bed you're filling,
/// occasionally one of them golden. Replaces the blind auto-award.
struct SeedOffer: Equatable {
    let options: [SeedOption]
    let tier: CollectibleTier
    let fromDaily: Bool
    /// Where the chosen seed will be planted ("Poppy hollow") — for the confirmation.
    let bedDisplayName: String
}

// MARK: - Décor (earned at bed milestones, freely placeable)

/// A placeable décor piece. Earned when a bed blooms (one per bloomed bed, in the
/// area's pool order); lives in the area's basket until the player sets it down.
struct DecorItem: Codable, Identifiable {
    var id: UUID = UUID()
    var areaID: String
    /// Imageset name, e.g. "meadow_decor_birdbath".
    var assetName: String
    var isPlaced: Bool = false
    /// Position as fractions of the parcel (0…1). Only meaningful once placed.
    var x: Double = 0.5
    var y: Double = 0.85
}

// MARK: - Species naming (Herbarium + seed offers)

enum SpeciesName {
    /// Multi-word / special-case names the mechanical derivation would get wrong.
    private static let special: [String: String] = [
        "pond_plant_waterlily": "Water lily",
        "pond_plant_forgetmenot": "Forget-me-not",
        "flowerbeds_decor_watering_can": "Watering can",
    ]

    /// "meadow_plant_poppy" → "Poppy", "orchard_decor_ladder" → "Ladder".
    static func displayName(for assetBase: String) -> String {
        if let s = special[assetBase] { return s }
        let suffix = assetBase
            .replacingOccurrences(of: #"^[a-z]+_(plant|decor)_"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "_", with: " ")
        return suffix.prefix(1).uppercased() + suffix.dropFirst()
    }
}

/// A finishable group of collectibles — a flowerbed (garden) or a recipe (cucina).
struct CollectibleSet: Codable, Identifiable {
    var id: String
    var templateID: String
    var displayName: String
    var capacity: Int
    var members: [Collectible] = []

    var isFull: Bool { members.count >= capacity }
    var completedCount: Int { members.filter { $0.state == .complete }.count }
    /// True once every slot holds a fully-grown collectible — the celebration trigger.
    var isComplete: Bool { isFull && completedCount >= capacity }
}

// MARK: - Package descriptor (the Skin)

/// Look/feel tokens for a package. Mirrors hex tokens in ILLUSTRATION.md.
struct PackagePalette {
    var accentHex: String       // package accent (garden green, cucina coral)
    var stageHex: String        // bed/shelf fill
}

/// Ambient-life configuration. Fully fleshed out in step 3 (sun-by-time, breeze, critter).
struct AmbientConfig {
    var hasSun: Bool = true
    var hasBreeze: Bool = true
    /// Asset/identifier for the wandering critter (cat for garden).
    var critter: String = "cat"
}

/// A content package. Garden is the first instance; Italian food etc. are added by
/// supplying another descriptor — no new screens.
protocol CollectionPackage {
    var id: String { get }
    var displayName: String { get }
    /// Past-tense reward verb shown on award ("Planted", "Served").
    var rewardVerb: String { get }
    var palette: PackagePalette { get }
    var ambient: AmbientConfig { get }

    /// Capacity of an open set (a garden bed). Recipe-style packages override fill logic later.
    var setCapacity: Int { get }
    /// Human name for the Nth set in this package ("Wildflower bed", "Herb corner", …).
    func displayName(forSetIndex index: Int) -> String
    /// Asset base for a freshly earned collectible of the given tier.
    func assetBase(forTier tier: CollectibleTier) -> String
    /// Emoji fallback for the given tier.
    func emoji(forTier tier: CollectibleTier) -> String
}

// MARK: - Garden package

/// The garden: open beds of 5, filled by whatever you earn. Reuses the existing
/// `PlantAsset`/`PlantEmoji` pools so v1 art carries straight over.
struct GardenPackage: CollectionPackage {
    static let shared = GardenPackage()
    static let packageID = "garden"

    let id = GardenPackage.packageID
    let displayName = "My garden"
    let rewardVerb = "Planted"
    let palette = PackagePalette(accentHex: "#336135", stageHex: "#6B4A2E")
    let ambient = AmbientConfig(hasSun: true, hasBreeze: true, critter: "cat")
    let setCapacity = 5

    /// Bed names come from the owning area (Meadow beds get meadow names). Beds past
    /// the last area's capacity cycle its names with a numeral.
    func displayName(forSetIndex index: Int) -> String {
        let k = areaIndex(forBedIndex: index)
        let names = areas[k].bedNames
        let local = index - areaStartIndex(k)
        let name = names[local % names.count]
        let cycle = local / names.count
        return cycle == 0 ? name : "\(name) \(cycle + 1)"
    }

    private func tierToGridSize(_ tier: CollectibleTier) -> GridSize {
        switch tier {
        case .sprig:    return .five
        case .bloom:    return .six
        case .specimen: return .seven
        }
    }

    func assetBase(forTier tier: CollectibleTier) -> String {
        PlantAsset.random(for: tierToGridSize(tier))
    }

    func emoji(forTier tier: CollectibleTier) -> String {
        PlantEmoji.random(for: tierToGridSize(tier))
    }

    // MARK: - Areas (the world is a sequence of themed corners)
    //
    // Beds fill in order; every `bedCount` beds make one area. An area re-skins the
    // scenery and (eventually) the flora. v1 reuses existing plant art per area; bespoke
    // per-area flora (fruit, lilies) is a follow-up art task against ILLUSTRATION.md.

    let areas: [GardenArea] = [
        GardenArea(
            id: "flowerbeds", displayName: "Flowerbeds", systemIcon: "camera.macro", bedCount: 3,
            bedNames: ["Wildflower bed", "Herb corner", "Flower patch"],
            scenery: AreaScenery(grassTopHex: "#BCD892", grassBottomHex: "#9EC576",
                                 fenceHex: "#F2E9CF", shrubHex: "#739E57"),
            pools: [.sprig: FlowerbedsArt.plants, .bloom: FlowerbedsArt.plants, .specimen: FlowerbedsArt.plants],
            emojiPools: [.sprig: PlantEmoji.easy, .bloom: PlantEmoji.medium, .specimen: PlantEmoji.hard],
            decor: FlowerbedsArt.decor
        ),
        GardenArea(
            id: "orchard", displayName: "Orchard", systemIcon: "tree.fill", bedCount: 3,
            bedNames: ["Orchard row", "Apple corner", "Blossom walk"],
            scenery: AreaScenery(grassTopHex: "#AEC97E", grassBottomHex: "#8EB35E",
                                 fenceHex: "#EAD9B0", shrubHex: "#6E9A4A"),
            pools: [.sprig: OrchardArt.plants, .bloom: OrchardArt.plants, .specimen: OrchardArt.plants],
            emojiPools: [.sprig: PlantEmoji.easy, .bloom: PlantEmoji.hard, .specimen: PlantEmoji.hard],
            decor: OrchardArt.decor
        ),
        GardenArea(
            id: "pond", displayName: "Lily Pond", systemIcon: "drop.fill", bedCount: 3,
            bedNames: ["Lily shallows", "Reed bank", "Willow edge"],
            scenery: AreaScenery(grassTopHex: "#AFD0A6", grassBottomHex: "#8FC0A0",
                                 fenceHex: "#E6EAD0", shrubHex: "#5FA07A"),
            pools: [.sprig: PondArt.plants, .bloom: PondArt.plants, .specimen: PondArt.plants],
            emojiPools: [.sprig: PlantEmoji.easy, .bloom: PlantEmoji.medium, .specimen: PlantEmoji.medium],
            decor: PondArt.decor
        ),
        GardenArea(
            id: "meadow", displayName: "Meadow", systemIcon: "sun.max.fill", bedCount: 3,
            bedNames: ["Poppy hollow", "Daisy rise", "Buttercup run"],
            scenery: AreaScenery(grassTopHex: "#C8E08C", grassBottomHex: "#ACD06A",
                                 fenceHex: "#F4E8C8", shrubHex: "#7FA84E"),
            // First area on the painted-art pipeline (ART_PIPELINE.md): stateful
            // wildflowers with real seed/growing/complete art at every tier.
            pools: [.sprig: MeadowArt.plants, .bloom: MeadowArt.plants, .specimen: MeadowArt.plants],
            emojiPools: [.sprig: PlantEmoji.easy, .bloom: PlantEmoji.medium, .specimen: PlantEmoji.hard],
            decor: MeadowArt.decor
        ),
    ]

    /// Index of the area that owns a given global bed index (clamped to the last area).
    func areaIndex(forBedIndex i: Int) -> Int {
        var acc = 0
        for (k, a) in areas.enumerated() {
            acc += a.bedCount
            if i < acc { return k }
        }
        return areas.count - 1
    }

    func area(forBedIndex i: Int) -> GardenArea { areas[areaIndex(forBedIndex: i)] }

    /// Global bed index where area `k` begins.
    func areaStartIndex(_ k: Int) -> Int { areas.prefix(k).reduce(0) { $0 + $1.bedCount } }
}

// MARK: - Painted art pools (Assets.xcassets/Garden/, via tools/import_art.py)

/// Meadow-kit wildflowers. Each base name has `_seed/_growing/_complete` imagesets.
enum MeadowArt {
    static let plants = [
        "meadow_plant_poppy", "meadow_plant_daisy", "meadow_plant_cornflower",
        "meadow_plant_buttercup", "meadow_plant_lupine",
    ]
    static let decor = ["meadow_decor_birdbath", "meadow_decor_lantern", "meadow_decor_bench"]
}

enum FlowerbedsArt {
    static let plants = [
        "flowerbeds_plant_rose", "flowerbeds_plant_tulip", "flowerbeds_plant_hydrangea",
        "flowerbeds_plant_foxglove", "flowerbeds_plant_marigold",
    ]
    static let decor = ["flowerbeds_decor_watering_can", "flowerbeds_decor_trellis", "flowerbeds_decor_beehive"]
}

enum OrchardArt {
    static let plants = [
        "orchard_plant_apple", "orchard_plant_cherry", "orchard_plant_pear",
        "orchard_plant_plum", "orchard_plant_peach",
    ]
    static let decor = ["orchard_decor_ladder", "orchard_decor_basket", "orchard_decor_swing"]
}

enum PondArt {
    static let plants = [
        "pond_plant_waterlily", "pond_plant_lotus", "pond_plant_iris",
        "pond_plant_cattail", "pond_plant_forgetmenot",
    ]
    static let decor = ["pond_decor_footbridge", "pond_decor_rowboat", "pond_decor_birdhouse"]
}

// MARK: - Garden area descriptor

struct AreaScenery {
    let grassTopHex: String
    let grassBottomHex: String
    let fenceHex: String
    let shrubHex: String
}

struct GardenArea: Identifiable {
    let id: String
    let displayName: String
    let systemIcon: String
    let bedCount: Int
    /// Bed display names for this area, in fill order (cycled with a numeral if exceeded).
    let bedNames: [String]
    let scenery: AreaScenery
    let pools: [CollectibleTier: [String]]
    let emojiPools: [CollectibleTier: [String]]
    /// Placeable décor earned as this area's beds bloom (one per bloomed bed, in order).
    var decor: [String] = []

    /// Every species this area can grow (for the Herbarium — union of the tier pools).
    var allSpecies: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for tier in [CollectibleTier.sprig, .bloom, .specimen] {
            for s in pools[tier] ?? [] where seen.insert(s).inserted { out.append(s) }
        }
        return out
    }

    func asset(for tier: CollectibleTier) -> String {
        (pools[tier] ?? PlantAsset.easy).randomElement() ?? PlantAsset.easy[0]
    }
    func emoji(for tier: CollectibleTier) -> String {
        (emojiPools[tier] ?? PlantEmoji.easy).randomElement() ?? "🌱"
    }
}
