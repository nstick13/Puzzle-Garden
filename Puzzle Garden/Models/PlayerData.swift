import Foundation
import Observation

// MARK: - Supporting types

struct PlayerStats: Codable {
    var currentStreak: Int = 0
    var longestStreak: Int = 0
    var totalSolved: Int = 0
    var bestTimes: [GridSize: TimeInterval] = [:]
    // Mastery track (roadmap 2026-07-04 #7): recognition counters, never rewards.
    var flawlessSolves: Int = 0
    var thornsSolves: Int = 0

    private enum CodingKeys: String, CodingKey {
        case currentStreak, longestStreak, totalSolved, bestTimes
        case flawlessSolves, thornsSolves
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        longestStreak = try c.decodeIfPresent(Int.self, forKey: .longestStreak) ?? 0
        totalSolved   = try c.decodeIfPresent(Int.self, forKey: .totalSolved) ?? 0
        bestTimes     = try c.decodeIfPresent([GridSize: TimeInterval].self, forKey: .bestTimes) ?? [:]
        flawlessSolves = try c.decodeIfPresent(Int.self, forKey: .flawlessSolves) ?? 0
        thornsSolves   = try c.decodeIfPresent(Int.self, forKey: .thornsSolves) ?? 0
    }
}

struct Plant: Codable, Identifiable {
    var id: UUID = UUID()
    var emoji: String
    var assetName: String?
    var earnedDate: String
    var fromDaily: Bool
    var difficulty: GridSize
    var gardenRow: Int
    var gardenCol: Int
}

struct DailyResult: Codable {
    var date: String
    var gridSize: GridSize
    var solveTime: TimeInterval
    var completed: Bool
}

// MARK: - Persistent store (JSON file)

struct PlayerDataStore: Codable {
    var schemaVersion: Int = 1
    var stats: PlayerStats = PlayerStats()
    /// Legacy v1 collection. Still written for one version as a rollback safety net.
    var garden: [Plant] = []
    /// v2 source of truth, keyed by package id ("garden", "cucina", …).
    var collections: [String: [CollectibleSet]] = [:]
    var dailyHistory: [String: DailyResult] = [:]
    var lastPlayedDate: String?
    /// Last date the daily growth tick ran, so each collectible advances at most once per day.
    var lastGrowthDate: String?
    /// Last date ANY puzzle was solved (daily or free play). Drives wilting, independent of the
    /// daily-only streak clock in `lastPlayedDate`.
    var lastTendedDate: String?
    /// Bed (set) ids whose "in bloom" celebration has already played, so it fires once.
    var celebratedSetIDs: Set<String> = []
    /// Décor pieces earned at bed-bloom milestones (basket + placed positions).
    var decorItems: [DecorItem] = []
    /// Watering-can pacing (see GARDEN_V2.md §Next up #5). The day these counters describe;
    /// they reset when a solve lands on a new day.
    var wateringDate: String?
    var winsToday: Int = 0
    /// Wins accumulated toward the next seed choice, and the current goal (3, then 5).
    var meterFill: Int = 0
    var meterGoal: Int = 3
    /// A personal best guarantees a golden seed in the NEXT offer, even if the PB win
    /// itself didn't grant one (meter still filling).
    var rareGuaranteed: Bool = false
    /// Morning watering ritual: overflow wins (ones that only fill the meter) fill the
    /// can; it stays full until spent on one plant, one step, once per calendar day.
    var waterCanReady: Bool = false
    var lastWateredDate: String?
    /// v3 source of truth: the paper hill. Absent in older saves, which move in on first launch;
    /// everything above stays in the file untouched.
    var hill: HillProgress?

    init() {}

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, stats, garden, collections, dailyHistory
        case lastPlayedDate, lastGrowthDate, lastTendedDate, celebratedSetIDs
        case decorItems, wateringDate, winsToday, meterFill, meterGoal, rareGuaranteed
        case waterCanReady, lastWateredDate, hill
    }

    /// Tolerant decode: missing keys fall back to defaults so v1 save files (which lack the
    /// v2 fields) load without throwing — otherwise the decode would fail and wipe the garden.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        stats         = try c.decodeIfPresent(PlayerStats.self, forKey: .stats) ?? PlayerStats()
        garden        = try c.decodeIfPresent([Plant].self, forKey: .garden) ?? []
        collections   = try c.decodeIfPresent([String: [CollectibleSet]].self, forKey: .collections) ?? [:]
        dailyHistory  = try c.decodeIfPresent([String: DailyResult].self, forKey: .dailyHistory) ?? [:]
        lastPlayedDate = try c.decodeIfPresent(String.self, forKey: .lastPlayedDate)
        lastGrowthDate = try c.decodeIfPresent(String.self, forKey: .lastGrowthDate)
        lastTendedDate = try c.decodeIfPresent(String.self, forKey: .lastTendedDate)
        celebratedSetIDs = try c.decodeIfPresent(Set<String>.self, forKey: .celebratedSetIDs) ?? []
        decorItems    = try c.decodeIfPresent([DecorItem].self, forKey: .decorItems) ?? []
        wateringDate  = try c.decodeIfPresent(String.self, forKey: .wateringDate)
        winsToday     = try c.decodeIfPresent(Int.self, forKey: .winsToday) ?? 0
        meterFill     = try c.decodeIfPresent(Int.self, forKey: .meterFill) ?? 0
        meterGoal     = try c.decodeIfPresent(Int.self, forKey: .meterGoal) ?? 3
        rareGuaranteed = try c.decodeIfPresent(Bool.self, forKey: .rareGuaranteed) ?? false
        waterCanReady  = try c.decodeIfPresent(Bool.self, forKey: .waterCanReady) ?? false
        lastWateredDate = try c.decodeIfPresent(String.self, forKey: .lastWateredDate)
        hill = try c.decodeIfPresent(HillProgress.self, forKey: .hill)
    }
}

// MARK: - Plant asset names (SVG imagesets in Assets.xcassets/Plants/)

enum PlantAsset {
    static let easy:   [String] = ["Plants/herb_lavender", "Plants/herb_chamomile", "Plants/herb_clover", "Plants/herb_mint", "Plants/herb_thyme"]
    static let medium: [String] = ["Plants/flower_rose", "Plants/flower_foxglove", "Plants/flower_hydrangea", "Plants/flower_dahlia", "Plants/flower_sweetpeas"]
    static let hard:   [String] = ["Plants/tree_apple_blossom", "Plants/shrub_rosehip", "Plants/tree_elderflower", "Plants/vine_climbing_roses"]
    /// Assets pulled from rotation; existing planted instances are swapped on load.
    static let retired: [String] = ["Plants/vine_wisteria"]

    static func random(for difficulty: GridSize) -> String {
        let pool: [String]
        switch difficulty {
        case .five:  pool = easy
        case .six:   pool = medium
        // 7×7 and the larger Full Access sizes (8–9) all draw from the "hard" pool for now.
        case .seven, .eight, .nine: pool = hard
        }
        return pool.randomElement()!
    }
}

// MARK: - Plant emoji pools (fallback for legacy saved plants without assetName)

enum PlantEmoji {
    static let easy:   [String] = ["🌱", "🌿", "🪴", "☘️"]
    static let medium: [String] = ["🌸", "🌷", "🌻", "🌺", "💐"]
    static let hard:   [String] = ["🌳", "🌲", "🎋", "🎄"]

    static func random(for difficulty: GridSize) -> String {
        let pool: [String]
        switch difficulty {
        case .five:  pool = easy
        case .six:   pool = medium
        case .seven, .eight, .nine: pool = hard
        }
        return pool.randomElement()!
    }
}

// MARK: - PlayerData (observable singleton)

@Observable
final class PlayerData {
    static let shared = PlayerData()

    private(set) var stats: PlayerStats = PlayerStats()
    private(set) var garden: [Plant] = []
    /// v2 collections, keyed by package id. Garden lives at `GardenPackage.packageID`.
    private(set) var collections: [String: [CollectibleSet]] = [:]
    private(set) var dailyHistory: [String: DailyResult] = [:]
    private var lastPlayedDate: String?
    private var lastGrowthDate: String?
    private var lastTendedDate: String?
    private(set) var celebratedSetIDs: Set<String> = []
    private(set) var decorItems: [DecorItem] = []

    // Watering-can pacing (persisted).
    private var wateringDate: String?
    private(set) var winsToday: Int = 0
    private(set) var meterFill: Int = 0
    private(set) var meterGoal: Int = 3
    private var rareGuaranteed: Bool = false

    // Morning watering ritual (persisted).
    private(set) var waterCanReady: Bool = false
    private var lastWateredDate: String?

    /// v3: what has grown on the paper hill.
    private(set) var hill: HillProgress = HillProgress()
    /// What the most recent win did for the hill. Session-only; read by the win screen.
    private(set) var lastOutcome: HillProgress.Outcome?

    var lastAwardedPlant: Plant?
    /// True when the most recent solve beat an existing best time for its size.
    /// Session-only (not persisted); read by the win overlay.
    private(set) var lastSolveWasPersonalBest = false
    /// True when the most recent solve had zero wrong guesses. Session-only.
    private(set) var lastSolveWasFlawless = false
    /// The seed choice granted by the most recent solve, awaiting the player's pick.
    /// Session-only: dismissing the win overlay without choosing plants one at random.
    private(set) var pendingSeedOffer: SeedOffer?
    /// Area that received the most recently planted seed — the win overlay's
    /// "see it in your garden" flies the camera here. Session-only.
    private(set) var lastPlantedAreaIndex: Int?

    private static let gardenColumns = 6

    // MARK: - Loading and saving

    /// Something the player should hear about. Shown once by `ContentView`, then cleared.
    enum SaveProblem {
        case notSaved, usedBackup, startedOver
        var title: String {
            switch self {
            case .notSaved:    return "Your garden isn't saved yet"
            case .usedBackup:  return "We found your garden's spare copy"
            case .startedOver: return "Your garden couldn't be opened"
            }
        }
        var message: String {
            switch self {
            case .notSaved:    return "Your iPhone or iPad may be out of storage. Free up a little space and come back to Puzzle Garden, and it will try again."
            case .usedBackup:  return "The saved file was damaged, so this is your garden from the last time it opened properly. Your most recent wins may be missing."
            case .startedOver: return "The saved file was damaged, so you're starting with a new hill. The old file has been kept on this device and nothing will write over it."
            }
        }
    }
    var saveProblem: SaveProblem?

    private let file: SaveFile<PlayerDataStore>
    /// The save is there but can't be opened yet, so nothing may be written.
    private var isLocked = false
    private var hasUnsavedChanges = false

    private convenience init() {
        self.init(folder: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0])
    }

    /// Tests pass a folder of their own.
    init(folder: URL) {
        file = SaveFile(folder: folder)
        load()
    }

    private func load() {
        isLocked = false
        switch file.load() {
        case .none:                  take(PlayerDataStore())
        case .good(let store):
            // The last chance to keep a 2.x garden exactly as it was.
            if store.hill == nil { file.keepCopy(named: "player_data.before-3.0.json") }
            take(store)
        case .fromBackup(let store): take(store); saveProblem = .usedBackup; save()
        case .damaged:               take(PlayerDataStore()); saveProblem = .startedOver
        case .unreadable:            isLocked = true
        }
    }

    /// The app came to the front: try again at anything that didn't work before.
    func wake() {
        if isLocked { load() }
        if hasUnsavedChanges { save() }
    }

    private func take(_ loaded: PlayerDataStore) {
        var store = loaded
        Self.migrateIfNeeded(&store)
        Self.refreshBedNames(&store)
        Self.replaceRetiredAssets(&store)
        Self.migrateLegacyArt(&store)
        Self.normalizeDates(&store)
        stats = store.stats
        garden = store.garden
        collections = store.collections
        dailyHistory = store.dailyHistory
        lastPlayedDate = store.lastPlayedDate
        lastGrowthDate = store.lastGrowthDate
        lastTendedDate = store.lastTendedDate
        celebratedSetIDs = store.celebratedSetIDs
        decorItems = store.decorItems
        wateringDate = store.wateringDate
        winsToday = store.winsToday
        meterFill = store.meterFill
        meterGoal = store.meterGoal
        rareGuaranteed = store.rareGuaranteed
        waterCanReady = store.waterCanReady
        lastWateredDate = store.lastWateredDate
        let sets = store.collections[GardenPackage.packageID] ?? []
        hill = store.hill ?? HillProgress(moving: sets, areasUnlocked: Self.areasUnlocked(bedCount: sets.count))

        // Advance growth for any day(s) that passed while the app was closed.
        advanceGrowthIfNeeded()
        // Beds that bloomed via that growth (or an app update) may owe décor.
        reconcileDecorAwards()
        // An upgraded garden is saved straight away, whatever else happens today.
        if loaded.hill == nil { save() }
    }

    /// Dates used to be written in the phone's own numerals. Rewrite any that weren't 0-9.
    private static func normalizeDates(_ store: inout PlayerDataStore) {
        func plain(_ s: String) -> String { String(s.map { $0.wholeNumberValue.map { Character(String($0)) } ?? $0 }) }
        store.lastPlayedDate = store.lastPlayedDate.map(plain)
        store.lastGrowthDate = store.lastGrowthDate.map(plain)
        store.lastTendedDate = store.lastTendedDate.map(plain)
        store.wateringDate = store.wateringDate.map(plain)
        store.lastWateredDate = store.lastWateredDate.map(plain)
        store.dailyHistory = Dictionary(store.dailyHistory.map { key, day in
            var day = day; day.date = plain(day.date); return (plain(key), day)
        }, uniquingKeysWith: { first, _ in first })
    }

    /// Record that a bed's bloom celebration has played (fires once per bed).
    func markCelebrated(_ setID: String) {
        guard !celebratedSetIDs.contains(setID) else { return }
        celebratedSetIDs.insert(setID)
        save()
    }

    // MARK: - v2 collection accessors

    /// The garden package's sets (the beds), in fill order.
    var gardenSets: [CollectibleSet] {
        collections[GardenPackage.packageID] ?? []
    }

    /// Whole days since the last solve (any mode). 0 if never played or played today.
    /// Falls back to the streak clock for pre-v2 saves that have no `lastTendedDate` yet.
    var daysSinceTended: Int {
        guard let last = lastTendedDate ?? lastPlayedDate,
              let lastDate = Self.dateFormatter().date(from: last),
              let todayDate = Self.dateFormatter().date(from: Self.todayString())
        else { return 0 }
        let cal = Calendar(identifier: .gregorian)
        let days = cal.dateComponents([.day], from: lastDate, to: todayDate).day ?? 0
        return max(0, days)
    }

    /// Wilt threshold — gentle, fully reversible (see GARDEN_V2.md §Wilting). Tune here.
    static let wiltThresholdDays = 5

    /// True when the scene should show the wilted presentation. Derived, never persisted.
    var isWilted: Bool { daysSinceTended >= Self.wiltThresholdDays }

    // MARK: - Record a solve

    /// `dailyDate` is the day a daily belongs to, nil for Free Play. A daily finished after
    /// midnight still counts for its own day, and leaves the new day's puzzle to be played.
    func recordSolve(difficulty: GridSize, solveTime: TimeInterval, dailyDate: String?,
                     species: HillSpecies, flawless: Bool = false, thorns: Bool = false) {
        let today = Self.todayString()

        if let dailyDate {
            // Replaying a daily is fine, but it earns nothing twice.
            guard dailyHistory[dailyDate] == nil else {
                lastOutcome = nil
                lastSolveWasPersonalBest = false
                lastSolveWasFlawless = false
                return
            }
            dailyHistory[dailyDate] = DailyResult(
                date: dailyDate, gridSize: difficulty, solveTime: solveTime, completed: true
            )
            updateStreak(for: dailyDate)
        }

        stats.totalSolved += 1

        // Mastery track: recognition only — no seeds, no growth.
        lastSolveWasFlawless = flawless
        if flawless { stats.flawlessSolves += 1 }
        if thorns { stats.thornsSolves += 1 }

        // A "personal best" means beating a time you already had — the first solve
        // of a size sets the bar quietly rather than celebrating by default.
        lastSolveWasPersonalBest = false
        if let best = stats.bestTimes[difficulty] {
            if solveTime < best {
                stats.bestTimes[difficulty] = solveTime
                lastSolveWasPersonalBest = true
            }
        } else {
            stats.bestTimes[difficulty] = solveTime
        }

        lastOutcome = hill.win(for: species, personalBest: lastSolveWasPersonalBest)

        // Any solve tends the garden — clears a wilt lapse.
        lastTendedDate = today

        save()
    }

    // MARK: - Watering can (reward pacing)

    /// Counts this win and reports whether it earns a seed choice. The first win of a
    /// day always grants; later wins fill the meter (3 wins for the second choice of
    /// the day, 5 for every one after — capped). Meter progress CARRIES OVER at day
    /// rollover — a paying casual's every win moves the garden — only the goal
    /// escalation and the daily counters reset (roadmap 2026-07-04 #1).
    private func advanceWateringCan(today: String) -> Bool {
        if wateringDate != today {
            wateringDate = today
            winsToday = 0
            meterGoal = 3
        }
        winsToday += 1
        if winsToday == 1 { return true }
        meterFill += 1
        if meterFill >= meterGoal {
            meterFill = 0
            meterGoal = 5
            return true
        }
        // An overflow win (meter still filling) tops up the morning watering can.
        waterCanReady = true
        return false
    }

    /// Wins still needed before the next seed choice (for the meter UI).
    var winsUntilNextSeed: Int { max(1, meterGoal - meterFill) }

    // MARK: - Morning watering ritual (roadmap 2026-07-04 #3)

    /// The can is full and hasn't been poured today. Strictly one plant / one step /
    /// once per calendar day — never purchasable, never stacked.
    var canWaterToday: Bool { waterCanReady && lastWateredDate != Self.todayString() }

    /// Pour the can on the plant in a bed slot: advances its growth one step and
    /// spends the can (refilled by the next overflow win). Fully-grown plants
    /// can't be watered. Returns whether the pour landed.
    @discardableResult
    func waterCollectible(setID: String, slot: Int) -> Bool {
        guard canWaterToday,
              var sets = collections[GardenPackage.packageID],
              let bedIndex = sets.firstIndex(where: { $0.id == setID }),
              let m = sets[bedIndex].members.firstIndex(where: { $0.slot == slot }),
              sets[bedIndex].members[m].state != .complete
        else { return false }

        sets[bedIndex].members[m].state = sets[bedIndex].members[m].state.advanced
        collections[GardenPackage.packageID] = sets
        lastWateredDate = Self.todayString()
        waterCanReady = false
        save()
        return true
    }

    // MARK: - Seed offers (the desire loop)

    /// Three species from the area of the bed the seed will land in; the golden roll
    /// upgrades one of them. Golden odds rise with same-day wins (pity), and a PB
    /// guarantees it.
    private func makeSeedOffer(difficulty: GridSize, isDaily: Bool) -> SeedOffer {
        let pkg = GardenPackage.shared
        let tier = CollectibleTier(gridSize: difficulty)
        let sets = collections[pkg.id] ?? []
        let bedIndex = sets.firstIndex { !$0.isFull } ?? sets.count
        let area = pkg.area(forBedIndex: bedIndex)
        let bedName = bedIndex < sets.count ? sets[bedIndex].displayName
                                            : pkg.displayName(forSetIndex: bedIndex)

        var pool = (area.pools[tier] ?? MeadowArt.plants).shuffled()
        // Daily discovery seed: the daily's offer always includes a species the
        // Herbarium hasn't seen, so every day gives collection progress — normal
        // picks once the area is fully discovered (roadmap 2026-07-04 #2).
        if isDaily, let fresh = pool.first(where: { !discoveredSpecies.contains($0) }) {
            pool.removeAll { $0 == fresh }
            pool.insert(fresh, at: 0)
        }
        let picks = Array(pool.prefix(3)).shuffled()

        // Golden roll: guaranteed after a PB; otherwise a base chance that climbs
        // with each same-day win so grinding chases quality, not quantity.
        let pity = Double(max(0, winsToday - 1)) * 0.05
        let chance = min(0.10 + pity, 0.5)
        let golden = rareGuaranteed || Double.random(in: 0..<1) < chance
        if golden { rareGuaranteed = false }
        let goldenIndex = golden ? Int.random(in: 0..<picks.count) : -1

        let options = picks.enumerated().map { i, base in
            SeedOption(assetBase: base, emoji: area.emoji(for: tier), isRare: i == goldenIndex)
        }
        return SeedOffer(options: options, tier: tier, fromDaily: isDaily, bedDisplayName: bedName)
    }

    /// Plant the chosen seed from the pending offer. Clears the offer.
    func plantSeed(_ option: SeedOption) {
        guard let offer = pendingSeedOffer else { return }
        let today = Self.todayString()

        // Legacy v1 dual-write (rollback safety net) stays in step: one Plant per planted seed.
        lastAwardedPlant = awardPlant(
            difficulty: gridSize(for: offer.tier), isDaily: offer.fromDaily, date: today
        )

        awardCollectible(
            tier: offer.tier, assetBase: option.assetBase, emoji: option.emoji,
            isRare: option.isRare, isDaily: offer.fromDaily, date: today
        )
        pendingSeedOffer = nil
        save()
    }

    /// If a seed offer is still open when the win overlay goes away, plant one at
    /// random — a granted seed is never lost to a hasty dismissal.
    func resolvePendingSeedOffer() {
        guard let offer = pendingSeedOffer, let pick = offer.options.randomElement() else { return }
        plantSeed(pick)
    }

    private func gridSize(for tier: CollectibleTier) -> GridSize {
        switch tier {
        case .sprig:    return .five
        case .bloom:    return .six
        case .specimen: return .seven
        }
    }

    func isDailySolved() -> Bool {
        dailyHistory[Self.todayString()] != nil
    }

    // MARK: - Streak logic

    private func updateStreak(for today: String) {
        // Never step back: a late finish can't undo a newer day.
        if let last = lastPlayedDate, last > today { return }
        let cal = Calendar(identifier: .gregorian)
        let fmt = Self.dateFormatter()

        guard let todayDate = fmt.date(from: today) else { return }
        let yesterday = cal.date(byAdding: .day, value: -1, to: todayDate)!
        let yesterdayStr = fmt.string(from: yesterday)

        if lastPlayedDate == yesterdayStr {
            stats.currentStreak += 1
        } else if lastPlayedDate != today {
            stats.currentStreak = 1
        }

        if stats.currentStreak > stats.longestStreak {
            stats.longestStreak = stats.currentStreak
        }

        lastPlayedDate = today
    }

    // MARK: - Plant award

    private func awardPlant(difficulty: GridSize, isDaily: Bool, date: String) -> Plant {
        let nextIndex = garden.count
        let row = nextIndex / Self.gardenColumns
        let col = nextIndex % Self.gardenColumns

        let plant = Plant(
            emoji: PlantEmoji.random(for: difficulty),
            assetName: PlantAsset.random(for: difficulty),
            earnedDate: date,
            fromDaily: isDaily,
            difficulty: difficulty,
            gardenRow: row,
            gardenCol: col
        )
        garden.append(plant)
        return plant
    }

    // MARK: - v2 rearrange

    /// Move/swap a collectible within its bed (tap-to-rearrange). `toSlot` may be empty
    /// (just moves) or occupied (swaps the two). No-op across different beds.
    func moveCollectible(setID: String, fromSlot: Int, toSlot: Int) {
        guard fromSlot != toSlot,
              var sets = collections[GardenPackage.packageID],
              let bedIndex = sets.firstIndex(where: { $0.id == setID }),
              let aIndex = sets[bedIndex].members.firstIndex(where: { $0.slot == fromSlot })
        else { return }

        if let bIndex = sets[bedIndex].members.firstIndex(where: { $0.slot == toSlot }) {
            sets[bedIndex].members[aIndex].slot = toSlot
            sets[bedIndex].members[bIndex].slot = fromSlot
        } else {
            sets[bedIndex].members[aIndex].slot = toSlot
        }
        collections[GardenPackage.packageID] = sets
        save()
    }

    // MARK: - v2 collectible award + growth

    /// Drop the chosen collectible (as `.seed`) into the garden's first non-full bed,
    /// opening a new bed when all are full. Species comes from the seed choice.
    private func awardCollectible(tier: CollectibleTier, assetBase: String, emoji: String,
                                  isRare: Bool, isDaily: Bool, date: String) {
        let pkg = GardenPackage.shared
        var sets = collections[pkg.id] ?? []

        // Find the active (first non-full) bed, or open a new one in its area.
        var activeIndex = sets.firstIndex { !$0.isFull }
        if activeIndex == nil {
            let newIndex = sets.count
            sets.append(CollectibleSet(
                id: "\(pkg.id)-bed-\(newIndex)",
                templateID: "bed",
                displayName: pkg.displayName(forSetIndex: newIndex),
                capacity: pkg.setCapacity
            ))
            activeIndex = sets.count - 1
        }

        guard let index = activeIndex else { return }
        lastPlantedAreaIndex = pkg.areaIndex(forBedIndex: index)
        let slot = sets[index].members.count
        let item = Collectible(
            packageID: pkg.id,
            setID: sets[index].id,
            assetBase: assetBase,
            emoji: emoji,
            tier: tier,
            state: .seed,
            slot: slot,
            earnedDate: date,
            fromDaily: isDaily,
            isRare: isRare
        )
        sets[index].members.append(item)
        collections[pkg.id] = sets
    }

    // MARK: - Herbarium (collection journal)

    /// Species (asset bases) present anywhere in the garden — the "discovered" set.
    var discoveredSpecies: Set<String> {
        Set(gardenSets.flatMap { $0.members.map(\.assetBase) })
    }

    /// Species of which at least one golden specimen grows.
    var discoveredGoldenSpecies: Set<String> {
        Set(gardenSets.flatMap { $0.members.filter(\.isRare).map(\.assetBase) })
    }

    // MARK: - Décor (earned at bed blooms, freely placeable)

    /// Décor belonging to an area, split by placement.
    func placedDecor(inArea areaID: String) -> [DecorItem] {
        decorItems.filter { $0.areaID == areaID && $0.isPlaced }
    }
    func basketDecor(inArea areaID: String) -> [DecorItem] {
        decorItems.filter { $0.areaID == areaID && !$0.isPlaced }
    }

    /// Set the next basket piece down on the parcel grass (the player drags it from there).
    func placeNextDecor(inArea areaID: String) {
        guard let i = decorItems.firstIndex(where: { $0.areaID == areaID && !$0.isPlaced })
        else { return }
        decorItems[i].isPlaced = true
        // Stagger default drop spots so two pieces never land exactly on top of each other.
        let placedCount = placedDecor(inArea: areaID).count
        decorItems[i].x = [0.22, 0.5, 0.78][placedCount % 3]
        decorItems[i].y = 0.88
        save()
    }

    /// Persist a décor drag (fractions of the parcel, clamped clear of the edges).
    func moveDecor(id: UUID, x: Double, y: Double) {
        guard let i = decorItems.firstIndex(where: { $0.id == id }) else { return }
        decorItems[i].x = min(max(x, 0.08), 0.92)
        decorItems[i].y = min(max(y, 0.08), 0.94)
        save()
    }

    /// Tuck a placed piece back into the basket.
    func returnDecorToBasket(id: UUID) {
        guard let i = decorItems.firstIndex(where: { $0.id == id }) else { return }
        decorItems[i].isPlaced = false
        save()
    }

    /// Every bloomed bed earns its area's next décor piece (in pool order). Runs on
    /// launch after the growth tick, so newly bloomed beds pay out; idempotent.
    private func reconcileDecorAwards() {
        let pkg = GardenPackage.shared
        var changed = false
        for k in pkg.areas.indices {
            let area = pkg.areas[k]
            guard !area.decor.isEmpty else { continue }
            let target = min(areaBloomedBeds(k), area.decor.count)
            let have = decorItems.filter { $0.areaID == area.id }.count
            for i in have..<target {
                decorItems.append(DecorItem(areaID: area.id, assetName: area.decor[i]))
                changed = true
            }
        }
        if changed { save() }
    }

    // MARK: - v2 area queries (for the world map + zoom)

    var gardenAreas: [GardenArea] { GardenPackage.shared.areas }

    /// Beds belonging to area `k` (a slice of the flat bed list, which fills in order).
    func setsForArea(_ k: Int) -> [CollectibleSet] {
        let pkg = GardenPackage.shared
        guard k < pkg.areas.count else { return [] }
        let start = pkg.areaStartIndex(k)
        let end = min(start + pkg.areas[k].bedCount, gardenSets.count)
        return start < end ? Array(gardenSets[start..<end]) : []
    }

    private static func areasUnlocked(bedCount: Int) -> Int {
        let pkg = GardenPackage.shared
        return pkg.areas.indices.filter { $0 == 0 || pkg.areaStartIndex($0) <= bedCount }.count
    }

    /// An area is reachable once the beds before it have begun filling.
    func isAreaUnlocked(_ k: Int) -> Bool {
        GardenPackage.shared.areaStartIndex(k) <= gardenSets.count
    }

    func areaBloomedBeds(_ k: Int) -> Int { setsForArea(k).filter { $0.isComplete }.count }

    func isAreaComplete(_ k: Int) -> Bool {
        let area = GardenPackage.shared.areas[k]
        let s = setsForArea(k)
        return s.count == area.bedCount && s.allSatisfy { $0.isComplete }
    }

    /// The area currently being tended (first unlocked, not-yet-complete area).
    var activeAreaIndex: Int {
        let pkg = GardenPackage.shared
        for k in pkg.areas.indices where isAreaUnlocked(k) && !isAreaComplete(k) { return k }
        return pkg.areas.count - 1
    }

    /// Advance growth once per calendar day: every collectible earned on an earlier day
    /// steps `.seed`→`.growing`→`.complete`. Today's rewards stay young until tomorrow.
    private func advanceGrowthIfNeeded() {
        let today = Self.todayString()
        guard lastGrowthDate != today else { return }

        for (pkgID, var sets) in collections {
            for s in sets.indices {
                for m in sets[s].members.indices where sets[s].members[m].earnedDate != today {
                    sets[s].members[m].state = sets[s].members[m].state.advanced
                }
            }
            collections[pkgID] = sets
        }
        lastGrowthDate = today
        save()
    }

    // MARK: - Migration (v1 garden → v2 collections)

    /// One-time, non-destructive: wrap legacy `Plant`s into the garden package as completed,
    /// bloomed beds. Old plants therefore appear as a finished garden — no loss. Runs only if
    /// the garden package hasn't been populated yet.
    private static func migrateIfNeeded(_ store: inout PlayerDataStore) {
        let gid = GardenPackage.packageID
        guard store.collections[gid] == nil else { return }

        let pkg = GardenPackage.shared
        var sets: [CollectibleSet] = []
        for (i, plant) in store.garden.enumerated() {
            let bedIndex = i / pkg.setCapacity
            if bedIndex >= sets.count {
                sets.append(CollectibleSet(
                    id: "\(gid)-bed-\(bedIndex)",
                    templateID: "bed",
                    displayName: pkg.displayName(forSetIndex: bedIndex),
                    capacity: pkg.setCapacity
                ))
            }
            sets[bedIndex].members.append(Collectible(
                id: plant.id,
                packageID: gid,
                setID: sets[bedIndex].id,
                assetBase: plant.assetName ?? pkg.assetBase(forTier: CollectibleTier(gridSize: plant.difficulty)),
                emoji: plant.emoji,
                tier: CollectibleTier(gridSize: plant.difficulty),
                state: .complete,
                slot: i % pkg.setCapacity,
                earnedDate: plant.earnedDate,
                fromDaily: plant.fromDaily
            ))
        }
        store.collections[gid] = sets
        // Pre-existing migrated beds are already bloomed — mark them celebrated so the
        // first v2 launch doesn't fire a storm of sparkles.
        store.celebratedSetIDs.formUnion(sets.filter { $0.isComplete }.map { $0.id })
        store.schemaVersion = max(store.schemaVersion, 2)
    }

    /// Re-derive every bed's display name from its fill order, so renames in
    /// `GardenPackage` always take effect even for beds saved under the old names.
    private static func refreshBedNames(_ store: inout PlayerDataStore) {
        let pkg = GardenPackage.shared
        guard var sets = store.collections[pkg.id] else { return }
        for i in sets.indices {
            sets[i].displayName = pkg.displayName(forSetIndex: i)
        }
        store.collections[pkg.id] = sets
    }

    /// Move every legacy-art plant (v1 `Plants/*` SVGs or emoji-only) onto the painted
    /// per-area pipeline: each one becomes a stateful species from its bed's owning area,
    /// picked deterministically off the collectible's id so it never changes per launch.
    /// Growth state is untouched (legacy plants are already `.complete`).
    private static func migrateLegacyArt(_ store: inout PlayerDataStore) {
        let pkg = GardenPackage.shared
        guard var sets = store.collections[pkg.id] else { return }
        var changed = false
        for i in sets.indices {
            let area = pkg.area(forBedIndex: i)
            for m in sets[i].members.indices {
                let member = sets[i].members[m]
                guard !member.hasStatefulArt else { continue }
                let pool = area.pools[member.tier] ?? MeadowArt.plants
                guard !pool.isEmpty else { continue }
                sets[i].members[m].assetBase = pool[Int(member.id.uuid.0) % pool.count]
                changed = true
            }
        }
        if changed { store.collections[pkg.id] = sets }
    }

    /// Swap any already-planted, now-retired plant art for a stable replacement from
    /// the current pool (keyed off the collectible's id so it doesn't change per launch).
    private static func replaceRetiredAssets(_ store: inout PlayerDataStore) {
        guard !PlantAsset.retired.isEmpty, !PlantAsset.hard.isEmpty else { return }
        for (pid, var sets) in store.collections {
            var changed = false
            for s in sets.indices {
                for m in sets[s].members.indices where PlantAsset.retired.contains(sets[s].members[m].assetBase) {
                    let pick = PlantAsset.hard[Int(sets[s].members[m].id.uuid.0) % PlantAsset.hard.count]
                    sets[s].members[m].assetBase = pick
                    changed = true
                }
            }
            if changed { store.collections[pid] = sets }
        }
    }

    // MARK: - Persistence

    private func save() {
        var store = PlayerDataStore()
        store.schemaVersion = 2
        store.stats = stats
        store.garden = garden
        store.collections = collections
        store.dailyHistory = dailyHistory
        store.lastPlayedDate = lastPlayedDate
        store.lastGrowthDate = lastGrowthDate
        store.lastTendedDate = lastTendedDate
        store.celebratedSetIDs = celebratedSetIDs
        store.decorItems = decorItems
        store.wateringDate = wateringDate
        store.winsToday = winsToday
        store.meterFill = meterFill
        store.meterGoal = meterGoal
        store.rareGuaranteed = rareGuaranteed
        store.waterCanReady = waterCanReady
        store.lastWateredDate = lastWateredDate
        store.hill = hill
        guard !isLocked else { hasUnsavedChanges = true; saveProblem = .notSaved; return }
        do {
            try file.save(store)
            hasUnsavedChanges = false
            if saveProblem == .notSaved { saveProblem = nil }
        } catch {
            hasUnsavedChanges = true
            saveProblem = .notSaved
        }
    }

    // MARK: - Date helpers

    static func todayString() -> String {
        dateFormatter().string(from: Date())
    }

    static func dateFormatter() -> DateFormatter {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")   // always 0-9, whatever the phone's language
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.timeZone = .current
        return fmt
    }
}
