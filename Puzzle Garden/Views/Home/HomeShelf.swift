import SwiftUI

// The shelf from the store page: a title, a cut-card plank, and a few of your own flowers
// standing on it. Home and the launch screen both draw it, in the same place, so one fades
// into the other without anything appearing to move.

// MARK: - Who is on the shelf

/// Up to three residents, picked once a day and remembered, so nobody swaps places mid-visit.
enum HomeCast {
    private static let key = "homeShelfCast"

    /// Left to right. Pass `featuring` to give someone the middle spot for the rest of the day.
    static func today(on hill: HillProgress, featuring: HillSpecies? = nil) -> [HillSpecies] {
        let day = PlayerData.todayString()
        let saved = (UserDefaults.standard.string(forKey: key) ?? "").split(separator: " ").map(String.init)
        // Saved with the middle one first.
        var cast = saved.first == day ? saved.dropFirst().compactMap(HillSpecies.init(rawValue:)).filter(hill.isHere) : []
        if let featuring, hill.isHere(featuring) {
            cast.removeAll { $0 == featuring }
            cast.insert(featuring, at: 0)
        }
        if cast.isEmpty { cast = [hill.neediest] }

        // A rival makes the best company. Everyone else takes turns by date.
        let middle = cast[0], turn = Int(day.filter(\.isNumber)) ?? 0
        func rank(_ s: HillSpecies) -> Int {
            s == middle.rival ? -2 : s.rival == middle ? -1 : (s.number * 7 + turn * 3) % 20
        }
        cast += hill.residents.filter { !cast.contains($0) }.sorted { (rank($0), $0.number) < (rank($1), $1.number) }
        cast = Array(cast.prefix(3))
        let new = [day] + cast.map(\.rawValue)
        if new != saved { UserDefaults.standard.set(new.joined(separator: " "), forKey: key) }

        if cast.count > 1 { cast.swapAt(0, 1) }
        return cast
    }
}

// MARK: - The set

/// Title, characters and shelf, full width. Everything else on Home goes below it.
struct HomeSet: View {
    let garden: HillGarden
    let cast: [HillSpecies]
    let night: Bool
    /// The whole screen, safe areas included, so Home and launch agree whatever bars they have.
    let screen: CGSize
    let topInset: CGFloat
    /// Launch pops the characters up; on Home they are already standing.
    var standing = true

    @State private var tapped: (species: HillSpecies, at: Date)?
    @State private var sproutTaps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var lettering: CGFloat = 47

    /// A newcomer on the way fills an empty place as a sprout, so a new garden looks expectant.
    private var hasSprout: Bool { garden.shown.newcomer != nil && cast.count < 3 }
    private var titleSize: CGFloat { min(lettering * max(1, min(screen.width / 430, 1.7)), screen.width / 7.6, 96) }
    private var scale: CGFloat {
        let fit = min(screen.width / 690, screen.height / 1290, 0.86)
        // Large text needs the room more than the flowers do.
        return typeSize.isAccessibilitySize ? fit * 0.72 : cast.count == 1 ? fit * 1.18 : fit
    }
    private var height: CGFloat {
        let needed = titleSize * 1.2 + 12 + HomeCharacter.box.height * scale
        return typeSize.isAccessibilitySize ? needed : max(needed, screen.height * 0.43 - topInset)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Spacer(minLength: 4)
                GardenTitle(size: titleSize, color: night ? Paper.cream : Paper.leafDeep)
                Spacer(minLength: 4)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(cast.enumerated()), id: \.element) { i, s in character(s, i) }
                    if hasSprout { sprout }
                }
                .colorMultiply(HomeLight.tint(night))
            }
            .frame(height: height)
            .zIndex(1)
            HomePlank().colorMultiply(HomeLight.tint(night))
        }
        .frame(maxWidth: .infinity)
    }

    private func character(_ s: HillSpecies, _ i: Int) -> some View {
        HomeCharacter(species: s, scale: scale, reduceMotion: reduceMotion) { mood(of: s, at: $0) }
            .contentShape(Rectangle())
            .onTapGesture {
                HapticsManager.shared.hapticDigMark()
                garden.greet(s)
                tapped = (s, .now)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(night ? "\(s.name), asleep" : s.name)
            .accessibilityHint("Says hello")
            .accessibilityAddTraits(.isButton)
            .modifier(PopUp(standing: standing, order: i, reduceMotion: reduceMotion))
    }

    private var sprout: some View {
        let still = reduceMotion
        return Image("hill_sprout").resizable().scaledToFit()
            .frame(width: 104 * scale)
            .shadow(color: Paper.shade.opacity(0.28), radius: 3, x: 5, y: 3)
            .keyframeAnimator(initialValue: 0.0, trigger: sproutTaps) { view, angle in
                view.rotationEffect(.degrees(still ? 0 : angle), anchor: .bottom)
            } keyframes: { _ in
                KeyframeTrack { CubicKeyframe(11, duration: 0.12); CubicKeyframe(-8, duration: 0.14); SpringKeyframe(0, duration: 0.4) }
            }
            .frame(width: max(150 * scale, 44), height: max(120 * scale, 44), alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture { HapticsManager.shared.hapticDigMark(); sproutTaps += 1 }
            .accessibilityElement()
            .accessibilityLabel("A sprout. Someone new is on their way.")
            .modifier(PopUp(standing: standing, order: cast.count, reduceMotion: reduceMotion))
    }

    // MARK: How they feel

    /// The garden decides the mood; the shelf only decides which way they look, since
    /// neighbours here aren't neighbours there.
    private func mood(of s: HillSpecies, at date: Date) -> HillMood {
        let mood = garden.mood(of: s, date: date)
        guard !garden.isNight(at: date) else { return mood }
        // Say hello to one and its rival notices.
        if let tapped, s.rival == tapped.species, !s.isSunny,
           (0.35..<2.4).contains(date.timeIntervalSince(tapped.at)) {
            return look(from: s, to: tapped.species) ?? mood
        }
        // First of all the flowers, and already keeping an eye on whoever that is.
        if cast.count == 1, hasSprout, mood == .content,
           Int(date.timeIntervalSinceReferenceDate / 2.5) % 4 == 1 { return .lookRight }
        guard mood == .lookLeft || mood == .lookRight, s != .forgetmenot else { return mood }
        return look(from: s, to: s.rival) ?? look(from: s, to: cast[cast.count / 2]) ?? mood
    }

    private func look(from a: HillSpecies, to b: HillSpecies) -> HillMood? {
        guard a != b, let i = cast.firstIndex(of: a), let j = cast.firstIndex(of: b) else { return nil }
        return j < i ? .lookLeft : .lookRight
    }
}

/// Up from the shelf like a page in a pop-up book.
private struct PopUp: ViewModifier {
    let standing: Bool, order: Int, reduceMotion: Bool
    func body(content: Content) -> some View {
        content
            .scaleEffect(x: standing ? 1 : 0.6, y: standing ? 1 : 0.001, anchor: .bottom)
            .opacity(standing ? 1 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.62).delay(Double(order) * 0.13), value: standing)
    }
}

/// One of them, standing on the shelf with a shadow on the wall behind.
private struct HomeCharacter: View {
    let species: HillSpecies
    let scale: CGFloat
    let reduceMotion: Bool
    let mood: (Date) -> HillMood

    /// Room for the tallest of them, in hill-canvas units.
    static let box = CGSize(width: 216, height: 392)

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            HillCharacter(species: species, mood: mood(ctx.date), t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
        }
        .frame(width: Self.box.width, height: Self.box.height, alignment: .bottom)
        .shadow(color: Paper.shade.opacity(0.20), radius: 9, x: 26, y: 12)
        .shadow(color: Paper.shade.opacity(0.26), radius: 3, x: 5, y: 4)
        .background(alignment: .bottom) {
            Ellipse().fill(Paper.shade.opacity(0.30)).frame(width: 120, height: 16).blur(radius: 6).offset(x: 14, y: 6)
        }
        .scaleEffect(scale, anchor: .bottom)
        .frame(width: Self.box.width * scale, height: Self.box.height * scale, alignment: .bottom)
    }
}

/// The shelf: a lit top and a thick front edge, running off both sides of the screen.
private struct HomePlank: View {
    var body: some View {
        VStack(spacing: -3) {
            PaperSheet(color: Color(red: 1.0, green: 0.945, blue: 0.870), corner: 2, seed: 21, lift: 0)
                .frame(height: 15)
            PaperSheet(color: Color(red: 0.984, green: 0.855, blue: 0.735), corner: 2, seed: 22, lift: 1)
                .frame(height: 24)
                // The soft shade a deep shelf throws down the wall.
                .shadow(color: Paper.shade.opacity(0.30), radius: 12, x: 8, y: 16)
        }
        .padding(.horizontal, -12)
        .padding(.top, -8)
        .accessibilityHidden(true)
    }
}

/// Day and night on the wall. Cards keep their own colours so they stay easy to read.
enum HomeLight {
    static func tint(_ night: Bool) -> Color { night ? Color(red: 0.62, green: 0.64, blue: 0.80) : .white }
}

struct HomeWall: View {
    let night: Bool
    var body: some View { PaperWall(leafShadow: !night).colorMultiply(HomeLight.tint(night)) }
}

// MARK: - Title

/// "Puzzle Garden", each letter cut out and stuck on by hand.
struct GardenTitle: View {
    let size: CGFloat
    var color = Paper.leafDeep

    private static let tilts: [Double] = [-3, 2, -1.5, 2.5, -2, 1.5, 0, 2, -2.5, 1.5, 3, -1.5, 2]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Array("Puzzle Garden".enumerated()), id: \.offset) { i, letter in
                Text(String(letter))
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .rotationEffect(.degrees(Self.tilts[i]))
                    .offset(y: i.isMultiple(of: 2) ? -1 : 1)
            }
        }
        .foregroundStyle(color)
        .fixedSize()
        .shadow(color: .white.opacity(0.5), radius: 0, x: -0.6, y: -0.8)
        .shadow(color: Paper.shade.opacity(0.38), radius: 1.5, x: 2, y: 2.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puzzle Garden")
        .accessibilityAddTraits(.isHeader)
    }
}
