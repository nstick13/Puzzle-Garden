import Foundation

// MARK: - Mastery track (roadmap 2026-07-04 #7)
//
// A pride axis for heavy play that never inflates the garden: time medals per grid
// size (derived from best times, never stored), flawless-solve and Thorns-solve
// counts (persisted in PlayerStats). No seeds, no growth — recognition only.

enum TimeMedal: Int, Comparable {
    case bronze = 1, silver, gold

    static func < (lhs: TimeMedal, rhs: TimeMedal) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The single tuning table: medal cutoffs in seconds per grid size.
    static func thresholds(for size: GridSize) -> (gold: TimeInterval, silver: TimeInterval, bronze: TimeInterval) {
        switch size {
        case .five:  return (gold:  45, silver:  90, bronze: 180)
        case .six:   return (gold:  75, silver: 150, bronze: 300)
        case .seven: return (gold: 120, silver: 240, bronze: 420)
        case .eight: return (gold: 180, silver: 330, bronze: 600)
        case .nine:  return (gold: 240, silver: 420, bronze: 780)
        }
    }

    /// Medal earned by a best time at a size, if any.
    static func medal(for time: TimeInterval, size: GridSize) -> TimeMedal? {
        let t = thresholds(for: size)
        if time <= t.gold   { return .gold }
        if time <= t.silver { return .silver }
        if time <= t.bronze { return .bronze }
        return nil
    }

    var displayName: String {
        switch self {
        case .gold:   return "Gold"
        case .silver: return "Silver"
        case .bronze: return "Bronze"
        }
    }
}
