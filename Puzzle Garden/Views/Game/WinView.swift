import SwiftUI

/// The moment after a win: the flower you played for, delighted, and what your win did for it.
struct WinView: View {
    let game: GameState
    let isDaily: Bool
    let playerData: PlayerData
    @Binding var nextSize: GridSize
    let isLoadingNext: Bool
    let canShare: Bool
    let watchItGrow: () -> Void
    let next: () -> Void
    let share: () -> Void
    let leave: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    private var store: StoreManager { .shared }
    /// Large text needs the room more than the picture does.
    private var pictureScale: CGFloat { typeSize.isAccessibilitySize ? 0.48 : 0.66 }
    private var species: HillSpecies { game.species }
    private var outcome: HillProgress.Outcome? { playerData.lastOutcome }

    var body: some View {
        ZStack {
            PaperWall()
            // Scrolls when large text makes the content taller than the screen.
            ScrollView {
                VStack(spacing: 20) {
                    portrait
                    VStack(spacing: 14) {
                        Text(headline)
                            .dynamicTypeSize(...Paper.largestLettering)
                            .font(Paper.title(.title)).foregroundStyle(Paper.leafDeep)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(growth)
                            .font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        tags
                        buttons.padding(.top, 4)
                    }
                    .padding(20)
                    .paperCard(lift: 1.5)
                }
                .padding(.horizontal, 22).padding(.vertical, 24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var portrait: some View {
        let patch = playerData.hill.patch(species)
        return TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            HillCharacter(species: species, mood: .delighted, t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
        }
        .background(alignment: .bottom) { HillBlooms(species: species, blooms: min(patch.blooms, 6), golden: patch.golden) }
        .frame(width: 560, height: 400, alignment: .bottom)
        .shadow(color: Paper.shade.opacity(0.28), radius: 6, x: 8, y: 6)
        .scaleEffect(pictureScale)
        .frame(width: 500 * pictureScale, height: 397 * pictureScale)
        .accessibilityHidden(true)
    }

    private var headline: String {
        outcome?.isNewcomer == true ? "\(species.name) is moving in!" : "\(species.name) is thrilled!"
    }

    private var growth: String {
        guard let o = outcome else { return "Everyone's had their water for today. A new puzzle comes tomorrow." }
        var lines: [String] = []
        if o.newBlooms > 0 { lines.append(o.newBlooms == 1 ? "One new bloom." : "\(o.newBlooms) new blooms.") }
        if o.turnedGolden { lines.append("Your best time turned one golden.") }
        if o.filled { lines.append("That's full bloom, and a butterfly has noticed.") }
        if let a = o.opened { lines.append("The \(a.name) is coming into color.") }
        if o.alsoArrived != nil { lines.append("And someone new has turned up.") }
        // Nothing bigger happened, so say what's coming.
        if !o.filled, o.opened == nil, o.alsoArrived == nil { lines.append(playerData.hill.next(for: species).line) }
        return lines.joined(separator: " ")
    }

    private var tags: some View {
        VStack(spacing: 8) {
            PaperTag(text: String(format: "%d:%02d", game.elapsedSeconds / 60, game.elapsedSeconds % 60), systemImage: "clock.fill")
            if playerData.lastSolveWasPersonalBest {
                PaperTag(text: "New best time", systemImage: "trophy.fill", color: Paper.gold)
            }
            if playerData.lastSolveWasFlawless {
                PaperTag(text: UserDefaults.standard.bool(forKey: "hardMode") ? "Not one wrong guess, in Thorns" : "Not one wrong guess",
                         systemImage: "checkmark.seal.fill")
            }
        }
    }

    /// Stacked when the words don't fit next to each other.
    private func sideBySide<Pair: View>(@ViewBuilder _ pair: () -> Pair) -> some View {
        let pair = pair()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { pair }
            VStack(spacing: 10) { pair }
        }
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            Button(outcome == nil ? "See the garden" : "Watch it grow", action: watchItGrow).buttonStyle(.paper())
            if !isDaily {
                sideBySide {
                    Button(action: next) {
                        if isLoadingNext { ProgressView().tint(Paper.ink) }
                        else { Text(store.canStartFreePlay ? "Next puzzle" : "Unlock Free Play") }
                    }
                    .buttonStyle(.paper(.secondary, seed: 7))
                    .disabled(isLoadingNext)
                    PaperSizeMenu(size: $nextSize)
                }
            }
            sideBySide {
                Button("Done", action: leave).buttonStyle(.paper(.quiet, seed: 11))
                Button(action: share) { Label("Share", systemImage: "square.and.arrow.up").fixedSize() }
                    .buttonStyle(.paper(.quiet, seed: 12))
                    .disabled(!canShare)
            }
        }
    }
}
