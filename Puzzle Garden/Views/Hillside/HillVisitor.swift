import SwiftUI

/// A small secret: someone different drops in on the hill each day, wherever it has opened.
enum HillVisitor: String, CaseIterable {
    case bee, ladybird, frog, hedgehog, mole, duck

    var area: HillArea {
        switch self {
        case .bee, .ladybird:  return .flowerbeds
        case .hedgehog, .mole: return .orchard
        case .frog, .duck:     return .pond
        }
    }

    /// Where its feet go, and how wide it is, in canvas units.
    var place: (at: CGPoint, width: CGFloat) {
        switch self {
        case .bee:      return (CGPoint(x: 740, y: 1985), 92)
        case .ladybird: return (CGPoint(x: 900, y: 2492), 78)
        case .hedgehog: return (CGPoint(x: 830, y: 1850), 120)
        case .mole:     return (CGPoint(x: 400, y: 1470), 120)
        case .frog:     return (CGPoint(x: 722, y: 596), 74)
        case .duck:     return (CGPoint(x: 965, y: 925), 96)
        }
    }

    static func today(on hill: HillProgress, _ date: Date = .now) -> HillVisitor? {
        let around = allCases.filter { hill.isOpen($0.area) }
        guard !around.isEmpty else { return nil }
        let day = Int(Calendar.current.startOfDay(for: date).timeIntervalSinceReferenceDate / 86_400)
        return around[day % around.count]
    }
}

struct HillVisitorView: View {
    let garden: HillGarden
    let reduceMotion: Bool
    /// Debug: show everyone at once.
    var everyone = false
    @State private var tapped: Date?

    var body: some View {
        ForEach(everyone ? HillVisitor.allCases : [HillVisitor.today(on: garden.shown)].compactMap { $0 }, id: \.self) { v in
            TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let startled = tapped.map { ctx.date.timeIntervalSince($0) < 0.9 } ?? false
                let hop = startled && !reduceMotion ? abs(sin(t * 10)) * 16 : 0
                Image("hill_visitor_\(v.rawValue)").resizable().scaledToFit()
                    .frame(width: v.place.width)
                    .rotationEffect(.degrees(reduceMotion ? 0 : sin(t * (v == .bee ? 3 : 1.1)) * (v == .bee ? 5 : 1.6)), anchor: .bottom)
                    .offset(x: v == .bee && !reduceMotion ? sin(t * 0.7) * 34 : 0,
                            y: (v == .bee && !reduceMotion ? sin(t * 2.3) * 12 : 0) - hop)
                    .shadow(color: .black.opacity(0.28), radius: 4, x: 5, y: v == .bee ? 14 : 4)
                    .padding(24)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        tapped = .now
                        HapticsManager.shared.hapticDigMark()
                    }
            }
            .accessibilityElement()
            .accessibilityLabel("A visiting \(v.rawValue)")
            .position(x: v.place.at.x, y: v.place.at.y - v.place.width * 0.4)
        }
    }
}
