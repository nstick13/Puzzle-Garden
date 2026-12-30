import SwiftUI

/// The hillside moves at 12 frames a second on purpose: it reads as stop-motion, and it
/// is cheap enough to run on every flower at once.
enum HillClock {
    static let origin = Date(timeIntervalSinceReferenceDate: 0)
    static func schedule(reduceMotion: Bool) -> PeriodicTimelineSchedule {
        .periodic(from: origin, by: reduceMotion ? 1 : 1.0 / 12)
    }
}

/// A character on its stem, bobbing and reacting. Drawn in hill-canvas units.
struct HillCharacter: View {
    let species: HillSpecies
    let mood: HillMood
    /// Seconds; drives the sway.
    let t: Double
    let reduceMotion: Bool

    var body: some View {
        let b = species.build
        let seed = Double(species.number) * 1.9
        var tilt = reduceMotion ? 0 : sin(t * 0.9 + seed) * 2
        var hop: CGFloat = 0
        var lean: CGFloat = 0
        switch mood {
        case .delighted: if !reduceMotion { tilt = sin(t * 9 + seed) * 7; hop = abs(sin(t * 9 + seed)) * 11 }
        case .lookLeft:  tilt = -6; lean = -7
        case .lookRight: tilt = 6; lean = 7
        case .sulking:   tilt = 9; hop = -12; lean = 8
        case .asleep, .content: break
        }
        return ZStack(alignment: .bottom) {
            Image("hill_stem_\(species.rawValue)").resizable().scaledToFit().frame(height: b.stem)
            Image(species.face(mood)).resizable().scaledToFit()
                .frame(width: b.head, height: b.head, alignment: .bottom)
                .rotationEffect(.degrees(tilt), anchor: .bottom)
                .offset(x: lean + b.lean, y: -(b.stem - b.tuck) - hop)
        }
        .rotationEffect(.degrees(reduceMotion ? 0 : sin(t * 1.25 + seed) * 1.4), anchor: .bottom)
    }
}

/// The small faceless blooms that fill in around a character. Two sheets sway against each
/// other, so nothing in here needs redrawing frame by frame.
struct HillBlooms: View {
    let species: HillSpecies
    let blooms: Int
    let golden: Int

    /// Blooms fill outwards from the character, so a patch always looks finished.
    private static let spread: [CGPoint] = [
        .init(x: -122, y: -26), .init(x: 128, y: -20), .init(x: -62, y: -84), .init(x: 70, y: -92),
        .init(x: -206, y: 2), .init(x: 212, y: 6), .init(x: -156, y: -104), .init(x: 164, y: -98),
        .init(x: -272, y: -58), .init(x: 276, y: -50), .init(x: 4, y: -140), .init(x: -238, y: -128),
        .init(x: 244, y: -122),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach((0..<min(blooms, Self.spread.count)).sorted { Self.spread[$0].y < Self.spread[$1].y }, id: \.self) { i in
                let p = Self.spread[i]
                Image("hill_mini_\(species.rawValue)" + (i < golden ? "_gold" : "")).resizable().scaledToFit()
                    .frame(height: species.build.mini * (1 + p.y / 900) * (0.92 + 0.16 * CGFloat((i * 7) % 5) / 4))
                    .scaleEffect(x: i.isMultiple(of: 2) ? 1 : -1, y: 1)
                    .rotationEffect(.degrees(Double((i * 5) % 7 - 3)), anchor: .bottom)
                    .offset(x: p.x, y: p.y - 24)
                    .transition(.asymmetric(insertion: .scale(scale: 0.01, anchor: .bottom), removal: .identity))
            }
        }
    }
}

/// A character and its blooms, in canvas units; the scene scales it.
struct HillPatchView: View {
    let garden: HillGarden
    let species: HillSpecies
    let reduceMotion: Bool

    static let size = CGSize(width: 680, height: 480)

    var body: some View {
        let patch = garden.shown.patch(species)
        ZStack(alignment: .bottom) {
            HillBlooms(species: species, blooms: patch.blooms, golden: patch.golden)
                .accessibilityHidden(true)   // the character's label says how they're doing
            TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
                let mood = garden.mood(of: species, date: ctx.date, catSide: catSide(ctx.date))
                ZStack(alignment: .bottom) {
                    HillCharacter(species: species, mood: mood, t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
                        .shadow(color: Color(red: 0.13, green: 0.10, blue: 0.03).opacity(0.30), radius: 6, x: 8, y: 5)
                    if patch.isFull {
                        HillButterfly(species: species, t: ctx.date.timeIntervalSinceReferenceDate,
                                      resting: garden.away || garden.isNight(at: ctx.date), reduceMotion: reduceMotion)
                    }
                    drops(ctx.date)
                }
                .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(mood, patch))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
        .shadow(color: Color(red: 0.13, green: 0.13, blue: 0.03).opacity(0.38), radius: 6, x: 11, y: 7)
    }

    @ViewBuilder
    private func drops(_ date: Date) -> some View {
        if let start = garden.wateredAt[species], !reduceMotion {
            let e = date.timeIntervalSince(start)
            if e >= 0, e < 1.4 {
                ForEach(0..<11, id: \.self) { i in
                    let p = min(max(e * 1.4 - Double((i * 4) % 11) * 0.07, 0), 1)
                    Image(systemName: "drop.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color(red: 0.47, green: 0.68, blue: 0.80))
                        .offset(x: CGFloat(i - 5) * 50, y: -430 + CGFloat(p) * 380)
                        .opacity(p > 0 && p < 1 ? 1 : 0)
                }
            }
        }
    }

    private func catSide(_ date: Date) -> Int? {
        guard species.area == .flowerbeds, !reduceMotion, !garden.away, !garden.isNight(at: date),
              !HillCatRound.isInBoat(date) || !garden.shown.isOpen(.pond) else { return nil }
        let cat = HillCatRound(date: date, asleep: false)
        guard cat.walking else { return nil }
        let w = HillMap.catWalk
        let d = w.lowerBound + (w.upperBound - w.lowerBound) * CGFloat(cat.x) - species.spot.x
        return abs(d) < 260 ? (d < 0 ? -1 : 1) : nil
    }

    private func label(_ mood: HillMood, _ p: HillProgress.Patch) -> String {
        var parts = [species.name]
        if mood == .sulking { parts.append("sulking") }
        if garden.away || garden.isNight(at: .now) { parts.append("asleep") }
        parts.append(p.status.lowercased())
        if p.golden > 0 { parts.append("\(p.golden) golden") }
        return parts.joined(separator: ", ")
    }
}

/// The ginger cat at the foot of the hill (or, now and then, not there at all).
struct HillCatView: View {
    let garden: HillGarden
    let reduceMotion: Bool

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            let boat = garden.shown.isOpen(.pond) && HillCatRound.isInBoat(ctx.date)
            let cat = HillCatRound(date: ctx.date, asleep: reduceMotion || garden.away || garden.isNight(at: ctx.date))
            let t = ctx.date.timeIntervalSinceReferenceDate
            let w = HillMap.catWalk
            Image(boat ? "hill_cat_boat" : cat.walking ? "hill_cat_walk" : "hill_cat_nap")
                .resizable().scaledToFit()
                .frame(width: boat ? 345 : 190)
                .scaleEffect(x: boat || cat.facingRight ? 1 : -1,
                             y: cat.walking && !boat ? 1 : 1 + (reduceMotion ? 0 : sin(t * 1.6) * 0.02), anchor: .bottom)
                .rotationEffect(.degrees(reduceMotion ? 0 : boat ? sin(t * 0.8) * 1.6 : cat.walking ? sin(t * 7) * 2.2 : 0), anchor: .bottom)
                .shadow(color: .black.opacity(0.28), radius: 5, x: 9, y: 6)
                .onTapGesture {
                    SoundManager.shared.playMeow()
                    HapticsManager.shared.hapticDigMark()
                }
                .accessibilityLabel(boat ? "Cat, asleep in the rowing boat" : "Cat")
                .position(boat ? HillMap.boat : CGPoint(x: w.lowerBound + (w.upperBound - w.lowerBound) * CGFloat(cat.x), y: HillMap.catY))
        }
    }
}
