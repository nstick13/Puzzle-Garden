import Foundation

/// What playing for a flower leads to. The cards say this in words rather than counting blooms.
enum HillNext: Equatable {
    /// Filling this patch brings someone new to the hill.
    case newcomer(wins: Int)
    /// Everyone is in; a little more growth and colour spreads to the next place.
    case opens(HillArea, wins: Int)
    case fullBloom(wins: Int)
    /// This one has all it needs. Someone else hasn't.
    case help(HillSpecies)
    /// Nobody needs anything, so it's about best times now.
    case golden
    case allGolden

    var line: String {
        switch self {
        case .newcomer(let n):     return "\(Self.wins(n)) and someone new moves in."
        case .opens(let a, let n): return "\(Self.wins(n)) and color reaches the \(a.name)."
        case .fullBloom(let n):    return "\(Self.wins(n)) to full bloom."
        case .help(let s):         return "In full bloom. \(s.name) could use you."
        case .golden:              return "In full bloom. Beat a best time and one bloom turns golden."
        case .allGolden:           return "Every last bloom is golden. Nobody's hearing the end of it."
        }
    }

    var symbol: String {
        switch self {
        case .newcomer:           return "figure.walk.arrival"
        case .opens:              return "paintpalette.fill"
        case .fullBloom:          return "leaf.fill"
        case .help:               return "heart.fill"
        case .golden, .allGolden: return "sparkles"
        }
    }

    private static func wins(_ n: Int) -> String {
        let words = ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
        return (1...words.count).contains(n) ? "\(words[n - 1]) more \(n == 1 ? "win" : "wins")" : "\(n) more wins"
    }
}

extension HillProgress {
    /// Wins the newest area still needs before the next one opens, once all its residents are in.
    var winsToOpenNext: (area: HillArea, wins: Int, blooms: Int)? {
        guard let next = HillArea(rawValue: areasOpen), let newest = HillArea(rawValue: areasOpen - 1),
              newest.residents.allSatisfy(isHere) else { return nil }
        let missing = Self.bloomsToOpenNext - newest.residents.reduce(0) { $0 + patch($1).blooms }
        return (next, max(Self.winsFor(missing), 1), missing)
    }

    func next(for s: HillSpecies) -> HillNext {
        let p = patch(s)
        guard !p.isFull else {
            if !patch(neediest).isFull { return .help(neediest) }
            return p.golden < Self.fullPatch ? .golden : .allGolden
        }
        let toFill = Self.winsFor(Self.fullPatch - p.blooms)
        if newcomer != nil { return .newcomer(wins: toFill) }
        // Only promise it if this patch alone has the room to get there.
        if let next = winsToOpenNext, s.area.rawValue == areasOpen - 1, next.blooms <= Self.fullPatch - p.blooms {
            return .opens(next.area, wins: next.wins)
        }
        return .fullBloom(wins: toFill)
    }

    private static func winsFor(_ blooms: Int) -> Int { (max(blooms, 0) + bloomsPerWin - 1) / bloomsPerWin }
}

extension HillProgress.Patch {
    var status: String {
        switch blooms {
        case 0:                           return "Just moved in"
        case HillProgress.fullPatch...:   return "In full bloom"
        case ..<(HillProgress.fullPatch / 2): return "Settling in"
        default:                          return "Spreading out"
        }
    }
    var spoken: String { status + (golden > 0 ? ", \(golden) golden." : ".") }
}
