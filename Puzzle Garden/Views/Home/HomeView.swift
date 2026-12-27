import SwiftUI

enum DifficultySelection: Hashable {
    case fixed(GridSize)
    case random

    var label: String {
        switch self {
        case .fixed(let size):
            return size.label
        case .random:
            return "Random"
        }
    }

    func resolveSize() -> GridSize {
        switch self {
        case .fixed(let size):
            return size
        case .random:
            return GridSize.allCases.randomElement()!
        }
    }
}

struct HomeView: View {
    var playerData: PlayerData
    var storeManager: StoreManager

    @State private var selectedDifficulty: DifficultySelection = .fixed(.five)
    @State private var activeGame: GameState?
    @State private var isGenerating = false
    @State private var showPaywall = false

    /// In-progress game holder — backing out of a puzzle never discards it.
    private var session: GameSession { GameSession.shared }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.97, green: 0.95, blue: 0.90)
                    .ignoresSafeArea()

                VStack(spacing: 32) {
                    Spacer()

                    // Logo / title
                    VStack(spacing: 6) {
                        Text("🌿")
                            .font(.system(size: 64))
                        Text("Puzzle Garden")
                            .font(.system(.largeTitle, design: .rounded).bold())
                            .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                        Text("Plant your logic")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))

                        if playerData.stats.currentStreak > 0 {
                            Text("\(playerData.stats.currentStreak)-day streak")
                                .font(.system(.caption, design: .rounded).bold())
                                .foregroundStyle(Color(red: 0.72, green: 0.55, blue: 0.35))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0.72, green: 0.55, blue: 0.35).opacity(0.15))
                                )
                        }
                    }

                    // Resume an in-progress puzzle (survives leaving to the garden).
                    if let inProgress = session.resumable {
                        Button { activeGame = inProgress } label: {
                            HStack {
                                Label("Resume \(inProgress.puzzle.difficulty.label) puzzle",
                                      systemImage: "play.fill")
                                    .font(.system(.headline, design: .rounded))
                                Spacer()
                                Text(timeLabel(inProgress.elapsedSeconds))
                                    .font(.system(.subheadline, design: .rounded))
                                    .monospacedDigit()
                                    .opacity(0.85)
                            }
                            .padding(.vertical, 14)
                            .padding(.horizontal, 18)
                            .background(Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.12))
                            .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.35),
                                            lineWidth: 1)
                            )
                            // The cat naps on the paused puzzle until you come back.
                            .overlay(alignment: .topTrailing) {
                                HStack(alignment: .top, spacing: 2) {
                                    CatView(asleep: true, walkPhase: 0, height: 24)
                                    Text("z z")
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25).opacity(0.7))
                                        .offset(y: -6)
                                }
                                .offset(x: -14, y: -19)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 32)
                    }

                    // Daily puzzle button (always free)
                    Button(action: generateDaily) {
                        HStack {
                            Label("Today's Puzzle", systemImage: "sun.max.fill")
                                .font(.system(.headline, design: .rounded))
                            if playerData.isDailySolved() {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(.headline))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            playerData.isDailySolved()
                                ? Color(red: 0.45, green: 0.65, blue: 0.48)
                                : Color(red: 0.25, green: 0.50, blue: 0.28)
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal, 32)

                    // Free play section (gated behind purchase)
                    VStack(spacing: 12) {
                        HStack {
                            Text("Free Play")
                                .font(.system(.footnote, design: .rounded).uppercaseSmallCaps())
                                .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                            if !storeManager.hasFullAccess && storeManager.canStartFreePlay {
                                Text("\(storeManager.freePlaysRemaining) free left")
                                    .font(.system(.caption, design: .rounded).bold())
                                    .foregroundStyle(Color(red: 0.72, green: 0.55, blue: 0.35))
                            } else if !storeManager.canStartFreePlay {
                                Image(systemName: "lock.fill")
                                    .font(.system(.caption))
                                    .foregroundStyle(Color(red: 0.72, green: 0.55, blue: 0.35))
                            }
                        }

                        Menu {
                            Picker("Difficulty", selection: $selectedDifficulty) {
                                ForEach(GridSize.allCases, id: \.self) { size in
                                    Text(size.label).tag(DifficultySelection.fixed(size))
                                }
                                Divider()
                                Text("🎲 Random").tag(DifficultySelection.random)
                            }
                        } label: {
                            HStack {
                                Text("Grid size")
                                    .font(.system(.subheadline, design: .rounded))
                                Spacer()
                                Text(selectedDifficulty.label)
                                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(.caption))
                            }
                            .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                            .background(Color(red: 0.96, green: 0.93, blue: 0.86))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(!storeManager.canStartFreePlay)
                        .padding(.horizontal, 32)
                        .opacity(storeManager.canStartFreePlay ? 1 : 0.5)

                        Button(action: handleFreePlayTap) {
                            Group {
                                if isGenerating {
                                    ProgressView()
                                        .tint(.white)
                                } else if storeManager.canStartFreePlay {
                                    Label("New Puzzle", systemImage: "leaf.fill")
                                        .font(.system(.headline, design: .rounded))
                                } else {
                                    Label("Unlock Free Play", systemImage: "lock.open.fill")
                                        .font(.system(.headline, design: .rounded))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color(red: 0.72, green: 0.55, blue: 0.35))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(isGenerating)
                        .padding(.horizontal, 32)
                        .sheet(isPresented: $showPaywall) { PaywallView() }
                    }

                    Spacer()
                }
            }
            .navigationDestination(item: $activeGame) { game in
                GameView(game: game, isDaily: session.isDaily, playerData: playerData)
            }
        }
    }

    // MARK: - Actions

    private func generateDaily() {
        // Today's daily already underway? Resume the board instead of resetting it.
        if let inProgress = session.resumable, session.isDaily {
            activeGame = inProgress
            return
        }
        generate(seed: DailyPuzzleManager.todaySeed(), difficulty: .five, isDaily: true)
    }

    private func handleFreePlayTap() {
        guard storeManager.canStartFreePlay else {
            showPaywall = true
            return
        }
        generateFreePlay()
    }

    private func generateFreePlay() {
        let seed = UInt64(Date().timeIntervalSince1970 * 1000)
        let difficulty = selectedDifficulty.resolveSize()
        generate(seed: seed, difficulty: difficulty, isDaily: false)
    }

    private func generate(seed: UInt64, difficulty: GridSize, isDaily: Bool) {
        isGenerating = true
        Task.detached(priority: .userInitiated) {
            let puzzle = PuzzleGenerator.generate(difficulty: difficulty, seed: seed)
            await MainActor.run {
                isGenerating = false
                guard let puzzle else { return }
                activeGame = session.start(puzzle: puzzle, isDaily: isDaily)
            }
        }
    }

    private func timeLabel(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

#Preview {
    HomeView(playerData: PlayerData.shared, storeManager: StoreManager.shared)
}
