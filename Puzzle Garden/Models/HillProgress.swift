import Foundation

/// What has grown on the hill. Saved with the player's data; nothing here ever shrinks.
///
/// The rules (V3.md): you play *for* a flower, and winning grows its patch. The daily brings
/// the next newcomer while there is room, then features whoever has grown least. A filled
/// patch attracts a newcomer too. An area's colour spreads once everyone in the area before
/// it has moved in and had some attention.
struct HillProgress: Codable, Equatable {
    static let fullPatch = 13
    static let bloomsPerWin = 2
    /// Blooms the newest area needs, across its five patches, before the next one opens.
    static let bloomsToOpenNext = 20

    struct Patch: Codable, Equatable {
        var blooms = 0
        /// Blooms turned golden by personal bests.
        var golden = 0
        var isFull: Bool { blooms >= HillProgress.fullPatch }
    }

    /// Keyed by the species ids in save files, so the cast can grow without a migration.
    private(set) var patches: [String: Patch] = [:]
    private(set) var areasOpen = 1

    /// A brand new hill: Marigold, alone.
    init() { patches[HillSpecies.marigold.assetBase] = Patch() }

    /// An existing garden moves in: everyone you own is here, each spare plant is more blooms,
    /// every golden plant is a golden bloom, and every corner you had reached is open.
    init(moving sets: [CollectibleSet], areasUnlocked: Int) {
        for item in sets.flatMap(\.members) {
            guard let s = HillSpecies(assetBase: item.assetBase) else { continue }
            var p = patches[s.assetBase] ?? Patch(blooms: -1)
            p.blooms = min(p.blooms + 2, Self.fullPatch)
            if item.isRare { p.golden += 1 }
            patches[s.assetBase] = p
        }
        for key in patches.keys { patches[key]!.golden = min(patches[key]!.golden, patches[key]!.blooms) }
        if patches.isEmpty { patches[HillSpecies.marigold.assetBase] = Patch(); return }
        let furthest = residents.map(\.area.rawValue).max() ?? 0
        areasOpen = min(max(areasUnlocked, furthest + 1), HillArea.allCases.count)
        for area in openAreas where !area.residents.contains(where: isHere) {
            patches[area.residents[0].assetBase] = Patch()
        }
    }

    // MARK: Reading

    func patch(_ s: HillSpecies) -> Patch { patches[s.assetBase] ?? Patch() }
    func isHere(_ s: HillSpecies) -> Bool { patches[s.assetBase] != nil }
    func isOpen(_ a: HillArea) -> Bool { a.rawValue < areasOpen }
    var openAreas: [HillArea] { HillArea.allCases.filter(isOpen) }
    var residents: [HillSpecies] { HillSpecies.allCases.filter(isHere) }

    /// Who moves in next, if an open area still has room.
    var newcomer: HillSpecies? { openAreas.flatMap(\.residents).first { !isHere($0) } }

    /// The resident who has had the least attention.
    var neediest: HillSpecies {
        residents.min { (patch($0).blooms, patch($0).golden, $0.number) < (patch($1).blooms, patch($1).golden, $1.number) } ?? .marigold
    }

    /// Who today's puzzle is played for.
    var dailySpecies: HillSpecies { newcomer ?? neediest }

    /// The same hill before its newest area opened, so growth can be shown before the opening.
    func with(areasOpen n: Int) -> HillProgress { var h = self; h.areasOpen = n; return h }

    // MARK: Winning

    struct Outcome: Equatable {
        let species: HillSpecies
        var newBlooms = 0
        var turnedGolden = false
        /// This win was the one that filled the patch.
        var filled = false
        /// The flower you played for has only just moved in.
        var isNewcomer = false
        /// Someone else who moved in because of this win.
        var alsoArrived: HillSpecies?
        var opened: HillArea?
    }

    mutating func win(for s: HillSpecies, personalBest: Bool = false) -> Outcome {
        var out = Outcome(species: s)
        out.isNewcomer = !isHere(s)
        var p = patch(s)
        let wasFull = p.isFull
        out.newBlooms = min(Self.bloomsPerWin, Self.fullPatch - p.blooms)
        p.blooms += out.newBlooms
        if personalBest, p.golden < p.blooms { p.golden += 1; out.turnedGolden = true }
        patches[s.assetBase] = p
        out.filled = p.isFull && !wasFull

        if out.filled, let next = newcomer {
            patches[next.assetBase] = Patch()
            out.alsoArrived = next
        }
        let newest = HillArea(rawValue: areasOpen - 1)!
        if areasOpen < HillArea.allCases.count, newest.residents.allSatisfy(isHere),
           newest.residents.reduce(0, { $0 + patch($1).blooms }) >= Self.bloomsToOpenNext {
            let next = HillArea(rawValue: areasOpen)!
            areasOpen += 1
            out.opened = next
            if out.alsoArrived == nil, let first = next.residents.first(where: { !isHere($0) }) {
                patches[first.assetBase] = Patch()
                out.alsoArrived = first
            }
        }
        return out
    }

    #if DEBUG
    /// Everyone home and in full bloom, for looking at.
    static var finished: HillProgress {
        var h = HillProgress()
        h.areasOpen = HillArea.allCases.count
        for s in HillSpecies.allCases { h.patches[s.assetBase] = Patch(blooms: fullPatch, golden: s.number % 4) }
        return h
    }
    #endif
}
