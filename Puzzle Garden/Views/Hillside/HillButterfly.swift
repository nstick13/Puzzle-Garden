import SwiftUI

/// A paper butterfly for every patch in full bloom. It sits on one bloom, then another, and now
/// and then on the character's head, who has to put up with it.
struct HillButterfly: View {
    let species: HillSpecies
    let t: Double
    /// Night, or nobody about: wings folded, not moving.
    let resting: Bool
    let reduceMotion: Bool

    /// Offsets from the foot of the patch, in canvas units.
    private var perches: [CGPoint] {
        let b = species.build
        return [CGPoint(x: 172, y: -b.mini - 92), CGPoint(x: -164, y: -b.mini - 98),
                CGPoint(x: b.lean + 26, y: -(b.stem - b.tuck) - b.head * 0.88)]
    }

    var body: some View {
        let stay = 7.0, hop = 1.5
        let clock = t + Double(species.number) * 2.3
        let turn = resting || reduceMotion ? 0 : Int(clock / (stay + hop))
        let into = resting || reduceMotion ? 0 : clock.truncatingRemainder(dividingBy: stay + hop)
        let from = perches[turn % 3], to = perches[(turn + 1) % 3]
        let flying = into > stay
        let p = flying ? (into - stay) / hop : 0
        let ease = p * p * (3 - 2 * p)
        let open = resting ? 0.22 : reduceMotion ? 0.85 : flying ? 0.3 + 0.7 * abs(sin(clock * 11)) : 0.62 + 0.38 * sin(clock * 1.6)

        ZStack {
            wing.scaleEffect(x: open, y: 1)
            wing.scaleEffect(x: -open, y: 1)
            Image("hill_butterfly_body").resizable().scaledToFit()
        }
        .frame(width: 112, height: 112)
        .rotationEffect(.degrees(flying ? (to.x > from.x ? 16 : -16) : turn.isMultiple(of: 2) ? 9 : -9))
        .shadow(color: .black.opacity(0.28), radius: flying ? 7 : 3, x: flying ? 12 : 4, y: flying ? 16 : 4)
        .offset(x: from.x + (to.x - from.x) * ease,
                y: from.y + (to.y - from.y) * ease - sin(p * .pi) * 70 + 40)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var wing: some View {
        // Each place on the hill has its own colour of butterfly.
        Image("hill_butterfly_wing").resizable().scaledToFit()
            .hueRotation(.degrees([0, -28, 165, 285][species.area.rawValue]))
    }
}
