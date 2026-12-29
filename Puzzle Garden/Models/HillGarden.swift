import SwiftUI

/// The hill as it looks right now: what has been shown growing so far, and how everyone feels.
/// `HillProgress` is the truth; this catches up with it while the player watches.
@Observable
final class HillGarden {
    enum Clock: String, CaseIterable { case auto = "Real time", day = "Day", night = "Night" }

    struct Reaction { let mood: HillMood; let start: Date; let end: Date }

    private(set) var shown: HillProgress
    private(set) var reactions: [HillSpecies: [Reaction]] = [:]
    /// When each patch was last watered; drives the falling drops.
    private(set) var wateredAt: [HillSpecies: Date] = [:]
    private(set) var away = false
    /// Debug: every hidden visitor at once, instead of one a day.
    var showsEveryVisitor = false
    var clock: Clock = .auto

    init(_ progress: HillProgress) { shown = progress }

    func isNight(at date: Date) -> Bool {
        switch clock {
        case .auto:  return SkyModel(date: date).isMoon
        case .day:   return false
        case .night: return true
        }
    }

    // MARK: Things that happen

    /// Show the hill as saved. Callers animate it, so new blooms pop and colour spreads.
    func show(_ progress: HillProgress) { shown = progress }

    /// A win for this flower: it drinks, laughs, and whoever watches it takes offence.
    func celebrate(_ s: HillSpecies, now: Date = .now) {
        wateredAt[s] = now
        react(s, [(.delighted, 0.5, 3.0)], now)
        for r in shown.residents where r != s && r.rival == s && !r.isSunny {
            react(r, [(Self.look(from: r, to: s), 1.4, 1.6), (.sulking, 3.0, 1.8)], now)
        }
    }

    /// The daily waters the whole hill.
    func waterEveryone(now: Date = .now) {
        for s in shown.residents {
            let wait = Double(s.number % 7) * 0.12
            wateredAt[s] = now.addingTimeInterval(wait)
            react(s, [(.delighted, 0.5 + wait, 2.6)], now)
        }
    }

    func greet(_ s: HillSpecies, now: Date = .now) {
        // At night a tap only makes it peek.
        react(s, [(isNight(at: now) ? .content : .delighted, 0, 1.6)], now)
    }

    /// They doze while you're gone. On your return a sunny one spots you first, then the others
    /// wake, act offended for a moment, and give in.
    func setAway(_ value: Bool, now: Date = .now) {
        away = value
        reactions = [:]
        guard !value else { return }
        let here = shown.residents
        let greeter = here.first(where: \.isSunny) ?? here.first
        for s in here {
            if s == greeter { react(s, [(.asleep, 0, 0.5), (.content, 0.5, 0.6), (.delighted, 1.1, 5.0)], now); continue }
            let wake = 1.4 + Double(s.number * 5 % 7) * 0.15
            react(s, [(.asleep, 0, wake), (s.isSunny ? .content : .sulking, wake, 1.9), (.delighted, wake + 1.9, 2.0)], now)
        }
    }

    private func react(_ s: HillSpecies, _ moods: [(HillMood, Double, Double)], _ now: Date) {
        reactions[s] = moods.map {
            Reaction(mood: $0.0, start: now.addingTimeInterval($0.1), end: now.addingTimeInterval($0.1 + $0.2))
        }
    }

    // MARK: How a flower feels

    private static func look(from a: HillSpecies, to b: HillSpecies) -> HillMood {
        b.spot.x < a.spot.x ? .lookLeft : .lookRight
    }

    /// A pure function of the garden and the time, so nothing needs its own timer.
    /// `catSide` is -1 / 1 when the cat is strolling past on that side, otherwise nil.
    func mood(of s: HillSpecies, date: Date, catSide: Int? = nil) -> HillMood {
        if let r = reactions[s]?.first(where: { date >= $0.start && date < $0.end }) { return r.mood }
        if away || isNight(at: date) { return .asleep }
        if let catSide { return catSide < 0 ? .lookLeft : .lookRight }

        let t = date.timeIntervalSinceReferenceDate + Double(s.number) * 1.7
        let roll = Self.roll(s.number, Int(t / 3))
        // Freshly watered, nobody has anything to be jealous about for a while.
        if let drank = wateredAt[s], (0..<60).contains(date.timeIntervalSince(drank)) {
            return roll < 4 ? .delighted : .content
        }
        switch s {
        case .daisy, .buttercup, .apple: if roll < 3 { return .delighted }
        case .poppy, .waterlily:         if roll < 4 { return .asleep }
        case .forgetmenot:               if roll < 2 { return .lookLeft } else if roll < 4 { return .lookRight }
        default:
            if shown.isHere(s.rival) {
                let jealous = shown.patch(s.rival).blooms > shown.patch(s).blooms
                if roll < (jealous ? 5 : 2) { return Self.look(from: s, to: s.rival) }
            }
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

    /// A small secret: about one hour in six, the cat has borrowed the rowing boat.
    static func isInBoat(_ date: Date) -> Bool {
        let hour = Int(date.timeIntervalSinceReferenceDate / 3600)
        return (hour &* 7 &+ hour / 24 &* 5) % 6 == 0
    }
}
