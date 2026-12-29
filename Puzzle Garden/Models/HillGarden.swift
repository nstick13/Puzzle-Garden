import SwiftUI

// MARK: - v3 hill prototype model
//
// One character per species. Playing for a flower adds blooms around it, so a single plant
// becomes a drift of colour (V3.md). Sample data only: lives in memory, never touches PlayerData.

enum HillSpecies: String, CaseIterable, Identifiable {
    case marigold, tulip, daisy
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    fileprivate var number: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

enum HillMood: String {
    case content, delighted, sulking, asleep
    case lookLeft = "look_left"
    case lookRight = "look_right"
}

/// The four landscapes, in the order they are reached (bottom of the hill first).
enum HillArea: Int, CaseIterable {
    case flowerbeds, orchard, pond, meadow
    var name: String { ["Flowerbeds", "Orchard", "Lily Pond", "Meadow"][rawValue] }
}

/// A character and the blooms that have grown around it.
struct HillPatch: Identifiable, Equatable {
    static let fullSize = 13

    let species: HillSpecies
    var blooms: Int
    var id: HillSpecies { species }
}

@Observable
final class HillGarden {
    enum Clock: String, CaseIterable { case auto = "Real time", day = "Day", night = "Night" }

    struct Reaction { let mood: HillMood; let start: Date; let end: Date }

    private(set) var patches = HillGarden.sample
    /// How many areas have their colour. The rest are bare paper.
    private(set) var areasReached = 1
    private(set) var reactions: [HillSpecies: [Reaction]] = [:]
    /// When each patch last grew; drives the water drops and the new blooms' pop.
    private(set) var grewAt: [HillSpecies: Date] = [:]
    private(set) var away = false
    var clock: Clock = .auto

    static let bloomsPerWin = 2
    private static let sample = [HillPatch(species: .marigold, blooms: 9),
                                 HillPatch(species: .tulip, blooms: 7),
                                 HillPatch(species: .daisy, blooms: 11)]

    func patch(_ s: HillSpecies) -> HillPatch { patches[s.number] }
    func isReached(_ area: HillArea) -> Bool { area.rawValue < areasReached }

    func isNight(at date: Date) -> Bool {
        switch clock {
        case .auto:  return SkyModel(date: date).isMoon
        case .day:   return false
        case .night: return true
        }
    }

    // MARK: Things that happen

    /// Stand-in for winning a puzzle played for this flower: it drinks, laughs and spreads.
    func win(for s: HillSpecies, now: Date = .now) {
        patches[s.number].blooms = min(patch(s).blooms + Self.bloomsPerWin, HillPatch.fullSize)
        grewAt[s] = now
        react(s, [(.delighted, 0.5, 3.0)], now)
        // The marigold notices when the tulip's patch gets bigger.
        if s == .tulip { react(.marigold, [(.lookRight, 1.4, 1.6), (.sulking, 3.0, 1.8)], now) }
    }

    func greet(_ s: HillSpecies, now: Date = .now) {
        // At night a tap only makes it peek.
        react(s, [(isNight(at: now) ? .content : .delighted, 0, 1.6)], now)
    }

    func reachNextArea() { areasReached = min(areasReached + 1, HillArea.allCases.count) }

    /// They doze while you're gone. On your return the daisy spots you first, then the others
    /// wake, act offended for a moment, and give in.
    func setAway(_ value: Bool, now: Date = .now) {
        away = value
        reactions = [:]
        guard !value else { return }
        react(.daisy, [(.asleep, 0, 0.5), (.content, 0.5, 0.6), (.delighted, 1.1, 4.2)], now)
        react(.marigold, [(.asleep, 0, 1.5), (.sulking, 1.5, 1.7), (.delighted, 3.2, 2.1)], now)
        react(.tulip, [(.asleep, 0, 1.9), (.sulking, 1.9, 2.0), (.delighted, 3.9, 1.6)], now)
    }

    /// Back to the very beginning: three flowers alone on a pale hill.
    func startOver() {
        for i in patches.indices { patches[i].blooms = 0 }
        areasReached = 1
        reactions = [:]; grewAt = [:]; away = false; clock = .auto
    }

    private func react(_ s: HillSpecies, _ moods: [(HillMood, Double, Double)], _ now: Date) {
        reactions[s] = moods.map {
            Reaction(mood: $0.0, start: now.addingTimeInterval($0.1), end: now.addingTimeInterval($0.1 + $0.2))
        }
    }

    // MARK: How a flower feels

    /// A pure function of the garden and the time, so nothing needs its own timer.
    /// `catSide` is -1 / 1 when the cat is strolling past on that side, otherwise nil.
    func mood(of s: HillSpecies, date: Date, catSide: Int? = nil) -> HillMood {
        if let r = reactions[s]?.first(where: { date >= $0.start && date < $0.end }) { return r.mood }
        if away || isNight(at: date) { return .asleep }
        if let catSide { return catSide < 0 ? .lookLeft : .lookRight }

        let t = date.timeIntervalSinceReferenceDate + Double(s.number) * 1.7
        let roll = Self.roll(s.number, Int(t / 3))
        switch s {
        case .marigold: if roll < (patch(.tulip).blooms > patch(.marigold).blooms ? 7 : 4) { return .lookRight }
        case .tulip:    if roll < 3 { return .lookLeft }
        case .daisy:    if roll < 3 { return .delighted }
        }
        // Blink.
        return t.truncatingRemainder(dividingBy: 4.3) < 0.17 ? .asleep : .content
    }

    /// Repeatable 0...9 for a flower and a moment.
    private static func roll(_ id: Int, _ beat: Int) -> Int {
        var h = UInt64(truncatingIfNeeded: beat) &* 0x9E3779B97F4A7C15 &+ UInt64(id + 1) &* 0xBF58476D1CE4E5B9
        h ^= h >> 31; h = h &* 0x94D049BB133111EB; h ^= h >> 29
        return Int(h % 10)
    }
}

// MARK: - The cat's round

/// Naps, strolls across the foot of the hill, naps on the other side, strolls back.
struct HillCatRound {
    /// 0 at the left end of the walk, 1 at the right.
    let x: Double
    let walking: Bool
    let facingRight: Bool

    init(date: Date, asleep: Bool) {
        let nap = 13.0, walk = 14.0
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2 * (nap + walk))
        if asleep || t < nap        { x = 0; walking = false; facingRight = true }
        else if t < nap + walk      { x = (t - nap) / walk; walking = true; facingRight = true }
        else if t < 2 * nap + walk  { x = 1; walking = false; facingRight = false }
        else                        { x = 1 - (t - 2 * nap - walk) / walk; walking = true; facingRight = false }
    }
}
