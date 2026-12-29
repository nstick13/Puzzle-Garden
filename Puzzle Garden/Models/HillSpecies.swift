import Foundation

/// The four landscapes, in the order they are reached (bottom of the hill first).
enum HillArea: Int, CaseIterable {
    case flowerbeds, orchard, pond, meadow
    var name: String { ["Flowerbeds", "Orchard", "Lily Pond", "Meadow"][rawValue] }
    /// In the order they move in.
    var residents: [HillSpecies] { HillSpecies.allCases.filter { $0.area == self } }
}

/// Everyone who can live on the hill, in the order they move in. One character per species.
enum HillSpecies: String, CaseIterable, Identifiable {
    case marigold, tulip, rose, hydrangea, foxglove
    case apple, cherry, pear, plum, peach
    case waterlily, lotus, iris, cattail, forgetmenot
    case daisy, poppy, buttercup, cornflower, lupine

    var id: String { rawValue }
    var number: Int { Self.allCases.firstIndex(of: self)! }
    var area: HillArea { HillArea(rawValue: number / 5)! }

    /// The species id used in save files since 2.0. Never change these.
    var assetBase: String { "\(area)_plant_\(rawValue)" }
    init?(assetBase: String) {
        guard let s = Self.allCases.first(where: { $0.assetBase == assetBase }) else { return nil }
        self = s
    }

    var name: String {
        switch self {
        case .waterlily: return "Water Lily"
        case .forgetmenot: return "Forget-me-not"
        default: return rawValue.capitalized
        }
    }

    /// One line of character, shown on their card.
    var line: String {
        switch self {
        case .marigold:    return "Was here first. Will mention it."
        case .tulip:       return "Not vain. Just accurate."
        case .rose:        return "Everything is a tragedy, darling."
        case .hydrangea:   return "Isn't one to gossip, but."
        case .foxglove:    return "Knows something. Won't say what."
        case .apple:       return "Already finished the homework."
        case .cherry:      return "It was the other one."
        case .pear:        return "Get off the lawn. Actually, stay."
        case .plum:        return "Writes poems. They're about rain."
        case .peach:       return "Yes, you may look."
        case .waterlily:   return "In no hurry whatsoever."
        case .lotus:       return "Found inner peace. Before you did."
        case .iris:        return "One simply does not slouch."
        case .cattail:     return "Thrilled. This is the thrilled face."
        case .forgetmenot: return "You remember me, right? Right?"
        case .daisy:       return "Likes you. Likes everyone. Likes this."
        case .poppy:       return "Five more minutes."
        case .buttercup:   return "HI! HELLO! HI!"
        case .cornflower:  return "Just one more chapter."
        case .lupine:      return "Has named most of the stars."
        }
    }

    /// Whoever this one keeps an eye on.
    var rival: HillSpecies {
        switch self {
        case .marigold: return .tulip
        case .tulip: return .marigold
        case .rose: return .hydrangea
        case .hydrangea: return .foxglove
        case .foxglove: return .rose
        case .apple: return .pear
        case .cherry: return .apple
        case .pear: return .cherry
        case .plum: return .peach
        case .peach: return .plum
        case .waterlily: return .lotus
        case .lotus: return .waterlily
        case .iris: return .cattail
        case .cattail: return .iris
        case .forgetmenot: return .lotus
        case .daisy: return .poppy
        case .poppy: return .buttercup
        case .buttercup: return .daisy
        case .cornflower: return .lupine
        case .lupine: return .cornflower
        }
    }

    /// The ones who can't stay cross with you.
    var isSunny: Bool { [.daisy, .buttercup, .apple, .forgetmenot].contains(self) }
}

enum HillMood: String {
    case content, delighted, sulking, asleep
    case lookLeft = "look_left"
    case lookRight = "look_right"
}

extension HillSpecies {
    func face(_ mood: HillMood) -> String { "hill_\(rawValue)_\(mood.rawValue)" }

    /// Where the character stands, in hill-canvas units.
    var spot: CGPoint {
        switch self {
        case .marigold:    return CGPoint(x: 300, y: 2440)
        case .tulip:       return CGPoint(x: 1210, y: 2450)
        case .rose:        return CGPoint(x: 450, y: 2175)
        case .hydrangea:   return CGPoint(x: 1060, y: 2180)
        case .foxglove:    return CGPoint(x: 1265, y: 1955)
        case .cherry:      return CGPoint(x: 280, y: 1690)
        case .pear:        return CGPoint(x: 775, y: 1735)
        case .apple:       return CGPoint(x: 1090, y: 1715)
        case .plum:        return CGPoint(x: 690, y: 1465)
        case .peach:       return CGPoint(x: 1235, y: 1480)
        case .waterlily:   return CGPoint(x: 800, y: 975)
        case .lotus:       return CGPoint(x: 1120, y: 1010)
        case .iris:        return CGPoint(x: 390, y: 770)
        case .cattail:     return CGPoint(x: 545, y: 1030)
        case .forgetmenot: return CGPoint(x: 1260, y: 620)
        case .poppy:       return CGPoint(x: 260, y: 360)
        case .daisy:       return CGPoint(x: 450, y: 250)
        case .lupine:      return CGPoint(x: 630, y: 285)
        case .cornflower:  return CGPoint(x: 1010, y: 235)
        case .buttercup:   return CGPoint(x: 1210, y: 355)
        }
    }

    /// Everything gets a little smaller towards the top of the hill.
    var scale: CGFloat { [0.82, 0.70, 0.60, 0.50][area.rawValue] }

    struct Build {
        /// Stem height; the longest side of the head; how far the head sits down over the stem;
        /// the height of the small blooms; how far the stem's top leans from its middle.
        let stem, head, tuck, mini: CGFloat
        var lean: CGFloat = 0
    }

    var build: Build {
        switch self {
        case .marigold:    return Build(stem: 172, head: 200, tuck: 46, mini: 168)
        case .tulip:       return Build(stem: 222, head: 186, tuck: 18, mini: 205)
        case .rose:        return Build(stem: 190, head: 208, tuck: 54, mini: 190)
        case .hydrangea:   return Build(stem: 180, head: 214, tuck: 50, mini: 172)
        case .foxglove:    return Build(stem: 175, head: 232, tuck: 34, mini: 222)
        case .apple:       return Build(stem: 190, head: 200, tuck: 92, mini: 226)
        case .cherry:      return Build(stem: 190, head: 214, tuck: 92, mini: 226)
        case .pear:        return Build(stem: 184, head: 214, tuck: 94, mini: 226)
        case .plum:        return Build(stem: 184, head: 200, tuck: 92, mini: 226)
        case .peach:       return Build(stem: 168, head: 208, tuck: 84, mini: 226)
        case .waterlily:   return Build(stem: 132, head: 214, tuck: 104, mini: 118)
        case .lotus:       return Build(stem: 168, head: 220, tuck: 22, mini: 206, lean: 10)
        case .iris:        return Build(stem: 200, head: 220, tuck: 50, mini: 206)
        case .cattail:     return Build(stem: 200, head: 232, tuck: 14, mini: 226)
        case .forgetmenot: return Build(stem: 190, head: 196, tuck: 72, mini: 178)
        case .daisy:       return Build(stem: 196, head: 204, tuck: 56, mini: 180)
        case .poppy:       return Build(stem: 200, head: 216, tuck: 54, mini: 200, lean: 13)
        case .buttercup:   return Build(stem: 184, head: 204, tuck: 56, mini: 180)
        case .cornflower:  return Build(stem: 200, head: 208, tuck: 56, mini: 196)
        case .lupine:      return Build(stem: 180, head: 236, tuck: 26, mini: 216)
        }
    }
}
