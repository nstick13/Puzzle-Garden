import SwiftUI

// What you can play, on cut card under the shelf.

// MARK: - The daily

struct HomeDailyCard: View {
    let playerData: PlayerData
    let solved: Bool
    @State private var starting = false
    private var launcher: GameLauncher { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeHeading(title: solved ? "Done for today" : "Today's puzzle", line: line) { streak }
            Button {
                starting = true
                launcher.playDaily()
            } label: {
                HomeBusyLabel(busy: starting && launcher.isGenerating) { Text(solved ? "Play it again" : "Play today's puzzle") }
            }
            .buttonStyle(.paper(solved ? .quiet : .primary, wide: !solved, seed: 3))
            .disabled(launcher.isGenerating)
        }
        .padding(18)
        .paperCard(seed: 2, lift: solved ? 0.7 : 1.4)
        .onChange(of: launcher.isGenerating) { _, busy in if !busy { starting = false } }
    }

    /// Never says who is coming: meeting them is the surprise.
    private var line: String {
        let hill = playerData.hill
        if solved {
            return hill.newcomer != nil ? "Someone new is due with tomorrow's puzzle." : "Everyone's had their water. See you tomorrow."
        }
        return hill.newcomer != nil ? "Someone new wants to move in. Solve it to find out who."
                                    : "It's for \(hill.neediest.name), and it waters the whole hill."
    }

    @ViewBuilder
    private var streak: some View {
        // Not the saved number, which outlives a streak that has ended.
        if case .going(let days, _, _) = DailyRun(stats: playerData.stats, history: playerData.dailyHistory) {
            PaperTag(text: "\(days) day streak", color: Paper.gold)
                .rotationEffect(.degrees(2))
        }
    }
}

// MARK: - Picking up where you left off

struct HomeResumeCard: View {
    let game: GameState
    let isDaily: Bool
    let loud: Bool
    /// There's only one cat, so with two paused it picks the daily.
    private var napping: Bool { isDaily || GameSession.shared.pausedDaily == nil }
    private var time: String { String(format: "%d:%02d", game.elapsedSeconds / 60, game.elapsedSeconds % 60) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PaperFace(game.species).frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 3) {
                    // The daily's newcomer is on the board already, so by now it's no secret.
                    Text(isDaily ? "Today's puzzle" : "\(game.species.name)'s puzzle")
                        .font(Paper.title(.title3)).foregroundStyle(Paper.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(game.puzzle.difficulty.label), \(time) so far")
                        .font(Paper.text(.body)).monospacedDigit().foregroundStyle(Paper.inkSoft)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Button("Resume") { GameLauncher.shared.resume(daily: isDaily) }
                .buttonStyle(.paper(loud ? .primary : .secondary, seed: 14))
                .accessibilityLabel("Resume \(isDaily ? "today's" : game.species.name + "'s") puzzle")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(seed: 6, lift: 1.4)
        .overlay(alignment: .topTrailing) { if napping { cat } }
        .padding(.top, napping ? 34 : 0)
    }

    /// The cat naps on the paused puzzle until you come back.
    private var cat: some View {
        Image("hill_cat_nap").resizable().scaledToFit()
            .frame(width: 76)
            .shadow(color: Paper.shade.opacity(0.3), radius: 2, x: 3, y: 2)
            .offset(x: -20, y: -45)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Free Play

enum DifficultySelection: Hashable {
    case fixed(GridSize)
    case random

    var label: String {
        switch self {
        case .fixed(let size): return size.label
        case .random: return "Random"
        }
    }

    func resolveSize() -> GridSize {
        switch self {
        case .fixed(let size): return size
        case .random: return GridSize.allCases.randomElement()!
        }
    }
}

struct HomeFreePlayCard: View {
    let species: HillSpecies
    let store: StoreManager
    let loud: Bool

    /// Shared with the garden and the win screen, which have no Random, so that is kept apart.
    @AppStorage("freePlaySize") private var size: GridSize = .five
    @AppStorage("freePlayRandomSize") private var isRandom = false
    @State private var starting = false
    private var launcher: GameLauncher { .shared }

    private var choice: Binding<DifficultySelection> {
        Binding {
            isRandom ? .random : .fixed(size)
        } set: { new in
            if case .fixed(let s) = new { size = s; isRandom = false } else { isRandom = true }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeHeading(title: "Free Play", line: nil) { allowance }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { play; sizes }
                VStack(spacing: 10) { play; sizes }
            }
        }
        .padding(18)
        .paperCard(seed: 4, lift: 1)
        .onChange(of: launcher.isGenerating) { _, busy in if !busy { starting = false } }
    }

    @ViewBuilder
    private var allowance: some View {
        if !store.canStartFreePlay {
            Image(systemName: "lock.fill").foregroundStyle(Paper.inkSoft).accessibilityLabel("Locked")
        } else if !store.hasFullAccess {
            Text("\(store.freePlaysRemaining) free left").font(Paper.label(.subheadline)).foregroundStyle(Paper.inkSoft)
        }
    }

    private var play: some View {
        Button {
            starting = true
            launcher.play(for: species, size: choice.wrappedValue.resolveSize())
        } label: {
            HomeBusyLabel(busy: starting && launcher.isGenerating) {
                if store.canStartFreePlay { Text("Play for \(species.name)") }
                else { Label("Unlock Free Play", systemImage: "lock.open.fill") }
            }
        }
        // The locked state never shouts.
        .buttonStyle(.paper(loud && store.canStartFreePlay ? .primary : .secondary, seed: 7))
        .disabled(launcher.isGenerating)
    }

    private var sizes: some View {
        Menu {
            Picker("Grid size", selection: choice) {
                ForEach(GridSize.allCases, id: \.self) { Text($0.label).tag(DifficultySelection.fixed($0)) }
                Divider()
                Label("Random", systemImage: "dice").tag(DifficultySelection.random)
            }
        } label: {
            // Matches PaperSizeMenu.
            HStack(spacing: 5) {
                Text(choice.wrappedValue.label)
                Image(systemName: "chevron.up.chevron.down").font(.system(.caption2).weight(.heavy))
            }
            .font(Paper.label())
            .foregroundStyle(Paper.ink)
            .fixedSize()
            .dynamicTypeSize(...Paper.largestLettering)
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .paperCard(Paper.creamDeep, corner: 16, seed: 9, lift: 0.4)
        }
        .disabled(!store.canStartFreePlay)
        .opacity(store.canStartFreePlay ? 1 : 0.5)
        .accessibilityLabel("Puzzle size, \(choice.wrappedValue.label)")
    }
}

// MARK: - Shared pieces

/// A card's heading with a small extra beside it, or under it when text is large.
private struct HomeHeading<Extra: View>: View {
    let title: String
    let line: String?
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { heading.fixedSize(); Spacer(minLength: 0); extra.fixedSize() }
                VStack(alignment: .leading, spacing: 6) { heading; extra }
            }
            if let line {
                Text(line).font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heading: some View {
        Text(title).font(Paper.title(.title3)).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
    }
}

/// Swaps in a spinner without the button changing size.
private struct HomeBusyLabel<Content: View>: View {
    let busy: Bool
    @ViewBuilder let content: Content
    var body: some View {
        content
            .opacity(busy ? 0 : 1)
            .overlay { if busy { ProgressView().accessibilityLabel("Getting your puzzle ready") } }
    }
}
