import SwiftUI

/// The hillside moves at 12 frames a second on purpose: it reads as stop-motion, and it
/// is cheap enough to run on every flower at once.
enum HillClock {
    static let origin = Date(timeIntervalSinceReferenceDate: 0)
    static func schedule(reduceMotion: Bool) -> PeriodicTimelineSchedule {
        .periodic(from: origin, by: reduceMotion ? 1 : 1.0 / 12)
    }
}

/// A character and its blooms. Drawn in hill-canvas units; the scene scales it.
struct HillPatchView: View {
    let garden: HillGarden
    let species: HillSpecies
    /// Where the character stands, and the cat's walk, in canvas units.
    let x: CGFloat
    let catWalk: ClosedRange<CGFloat>
    let reduceMotion: Bool

    static let size = CGSize(width: 680, height: 460)

    /// Blooms fill outwards from the character, so a patch always looks finished.
    private static let spread: [CGPoint] = [
        .init(x: -122, y: -26), .init(x: 128, y: -20), .init(x: -62, y: -84), .init(x: 70, y: -92),
        .init(x: -206, y: 2), .init(x: 212, y: 6), .init(x: -156, y: -104), .init(x: 164, y: -98),
        .init(x: -272, y: -58), .init(x: 276, y: -50), .init(x: 4, y: -140), .init(x: -238, y: -128),
        .init(x: 244, y: -122),
    ]

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let mood = garden.mood(of: species, date: ctx.date, catSide: catSide(ctx.date))
            let count = min(garden.patch(species).blooms, Self.spread.count)
            ZStack(alignment: .bottom) {
                ForEach((0..<count).sorted { Self.spread[$0].y < Self.spread[$1].y }, id: \.self) { i in
                    bloom(i, count: count, date: ctx.date)
                }
                character(mood, t: t)
                drops(ctx.date)
            }
            .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
            .shadow(color: Color(red: 0.13, green: 0.13, blue: 0.03).opacity(0.38), radius: 6, x: 11, y: 7)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(mood, count))
        }
    }

    private func bloom(_ i: Int, count: Int, date: Date) -> some View {
        let t = date.timeIntervalSinceReferenceDate
        let p = Self.spread[i]
        let depth = 1 + p.y / 900          // further back, slightly smaller
        let vary = 0.92 + 0.16 * CGFloat((i * 7) % 5) / 4
        let isNew = i >= count - HillGarden.bloomsPerWin
        return Image("hill_mini_\(species.rawValue)").resizable().scaledToFit()
            .frame(height: Metrics(species).mini * depth * vary)
            .scaleEffect(x: i.isMultiple(of: 2) ? 1 : -1, y: 1)
            .rotationEffect(.degrees((reduceMotion ? 0 : sin(t * 1.2 + Double(i) * 0.9) * 2) + Double((i * 5) % 7 - 3)), anchor: .bottom)
            .scaleEffect(isNew ? pop(date, delay: 1.0 + Double(count - i) * 0.25) : 1, anchor: .bottom)
            .offset(x: p.x, y: p.y - 24)
    }

    private func character(_ mood: HillMood, t: Double) -> some View {
        let m = Metrics(species)
        let seed = Double(x)
        var tilt = reduceMotion ? 0 : sin(t * 0.9 + seed) * 2
        var hop: CGFloat = 0
        var lean: CGFloat = 0
        switch mood {
        case .delighted: if !reduceMotion { tilt = sin(t * 9) * 7; hop = abs(sin(t * 9)) * 11 }
        case .lookLeft:  tilt = -6; lean = -7
        case .lookRight: tilt = 6; lean = 7
        case .sulking:   tilt = 11; hop = -18; lean = 10
        case .asleep, .content: break
        }
        return ZStack(alignment: .bottom) {
            Image("hill_stem_\(species.rawValue)").resizable().scaledToFit().frame(height: m.stem)
            Image("hill_\(species.rawValue)_\(mood.rawValue)").resizable().scaledToFit().frame(width: m.head)
                .rotationEffect(.degrees(tilt), anchor: .bottom)
                .offset(x: lean, y: -(m.stem - m.tuck) - hop)
        }
        .rotationEffect(.degrees(reduceMotion ? 0 : sin(t * 1.25 + seed) * 1.4), anchor: .bottom)
        .shadow(color: Color(red: 0.13, green: 0.10, blue: 0.03).opacity(0.30), radius: 6, x: 8, y: 5)
    }

    /// Sizes in canvas units. The character stands well above its own blooms.
    private struct Metrics {
        let stem: CGFloat, head: CGFloat, tuck: CGFloat, mini: CGFloat
        init(_ s: HillSpecies) {
            switch s {
            case .marigold: (stem, head, tuck, mini) = (172, 200, 46, 168)
            case .tulip:    (stem, head, tuck, mini) = (222, 164, 18, 205)
            case .daisy:    (stem, head, tuck, mini) = (196, 204, 56, 180)
            }
        }
    }

    /// Overshooting pop for blooms added by the latest win.
    private func pop(_ date: Date, delay: Double) -> CGFloat {
        guard let start = garden.grewAt[species], !reduceMotion else { return 1 }
        let e = date.timeIntervalSince(start) - delay
        if e < 0 { return 0.01 }
        if e > 1 { return 1 }
        return CGFloat(max(0.01, 1 - exp(-6 * e) * cos(11 * e)))
    }

    @ViewBuilder
    private func drops(_ date: Date) -> some View {
        if let start = garden.grewAt[species], !reduceMotion {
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
        guard species != .daisy, !reduceMotion, !garden.away, !garden.isNight(at: date) else { return nil }
        let cat = HillCatRound(date: date, asleep: false)
        guard cat.walking else { return nil }
        let d = catWalk.lowerBound + (catWalk.upperBound - catWalk.lowerBound) * CGFloat(cat.x) - x
        return abs(d) < 260 ? (d < 0 ? -1 : 1) : nil
    }

    private func label(_ mood: HillMood, _ count: Int) -> String {
        let extra = count == 0 ? "" : ", with \(count) blooms"
        switch mood {
        case .asleep where garden.away || garden.isNight(at: .now): return "\(species.name), asleep\(extra)"
        case .sulking: return "\(species.name), sulking\(extra)"
        default: return species.name + extra
        }
    }
}

/// The ginger cat at the foot of the hill.
struct HillCatView: View {
    let garden: HillGarden
    let walk: ClosedRange<CGFloat>
    let y: CGFloat
    let reduceMotion: Bool

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            let cat = HillCatRound(date: ctx.date, asleep: reduceMotion || garden.away || garden.isNight(at: ctx.date))
            let t = ctx.date.timeIntervalSinceReferenceDate
            Image(cat.walking ? "hill_cat_walk" : "hill_cat_nap")
                .resizable().scaledToFit()
                .frame(width: 190)
                .scaleEffect(x: cat.facingRight ? 1 : -1,
                             y: cat.walking ? 1 : 1 + (reduceMotion ? 0 : sin(t * 1.6) * 0.02), anchor: .bottom)
                .rotationEffect(.degrees(cat.walking ? sin(t * 7) * 2.2 : 0), anchor: .bottom)
                .shadow(color: .black.opacity(0.28), radius: 5, x: 9, y: 6)
                .onTapGesture {
                    SoundManager.shared.playMeow()
                    HapticsManager.shared.hapticDigMark()
                }
                .accessibilityLabel("Cat")
                .position(x: walk.lowerBound + (walk.upperBound - walk.lowerBound) * CGFloat(cat.x), y: y)
        }
    }
}
