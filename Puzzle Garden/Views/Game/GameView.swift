import SwiftUI
import StoreKit

struct GameView: View {
    @State private var game: GameState
    @State private var conflictTrigger = false   // drives shake animation
    @State private var shareImage: UIImage?
    @State private var showShare = false
    @State private var isLoadingNext = false      // generating the next Free Play puzzle
    /// Grid size for the next Free Play puzzle — changeable right on the win
    /// overlay, so switching sizes never needs a trip back to Home.
    @State private var nextSize: GridSize
    @State private var confirmClear = false
    @State private var showPaywall = false
    /// The seed just chosen from this win's offer (drives the planted confirmation).
    @State private var plantedSeed: SeedOption?
    @AppStorage("showRules") private var showRules = true
    /// The player's chosen "winning plant" — the marker placed on solved cells.
    /// Picked in the Herbarium; defaults to the classic leaf.
    @AppStorage("winningMarker") private var winningMarker = PuzzleMarker.defaultRaw
    // Thorns mode: hide solution-based feedback (wrong-✗, shake, correct-pop).
    // Generation fairness is untouched — every board stays no-guess solvable.
    @AppStorage("hardMode") private var hardMode = false

    /// The rating prompt is requested once, after the third win or later.
    @AppStorage("hasRequestedReview") private var hasRequestedReview = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    private let store = StoreManager.shared

    let isDaily: Bool
    var playerData: PlayerData

    /// Takes an existing GameState (owned by `GameSession`) so an in-progress board
    /// survives back-navigation and can be resumed from Home.
    init(game: GameState, isDaily: Bool = false, playerData: PlayerData) {
        _game = State(initialValue: game)
        _nextSize = State(initialValue: game.puzzle.difficulty)
        self.isDaily = isDaily
        self.playerData = playerData
    }

    var body: some View {
        // Top-level ZStack so game.showWin is read at body scope — not inside
        // GeometryReader, whose content closure may be re-invoked outside the
        // Observation tracking context, causing the win overlay to silently skip.
        ZStack {
            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal)
                    .padding(.vertical, 12)

                if showRules {
                    rulesBar
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                Spacer(minLength: 0)

                GeometryReader { geo in
                    let available = min(geo.size.width, geo.size.height)
                    let cellSize  = available / CGFloat(game.puzzle.size)

                    grid(cellSize: cellSize)
                        .modifier(ShakeModifier(trigger: conflictTrigger))
                        .gesture(dragGesture(cellSize: cellSize))
                        .frame(width: available, height: available)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, 16)

                Spacer(minLength: 0)
            }
            .background(Color(red: 0.97, green: 0.95, blue: 0.90))

            // Win overlay is outside GeometryReader so game.showWin is observed
            // at body scope. This guarantees the view re-renders on win.
            if game.showWin {
                winOverlay
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.8)),
                        removal: .opacity
                    ))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: game.showWin)
        .sheet(isPresented: $showShare) {
            if let img = shareImage {
                ShareSheet(items: [img, "Play Puzzle Garden 🌿", AppLinks.appStore])
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            wireWin(game)
            game.startTimer()
        }
        .onDisappear {
            game.stopTimer()
            // Never strand a granted seed: leaving the screen with the offer open
            // plants one at random.
            playerData.resolvePendingSeedOffer()
        }
        .task(id: game.showWin) {
            guard game.showWin else { return }
            shareImage = ShareCardView(puzzle: game.puzzle, elapsedSeconds: game.elapsedSeconds, isDaily: isDaily).rendered()
        }
        .onChange(of: game.wrongPlacement) { _, _ in
            if !hardMode { triggerShake() }
        }
        .onChange(of: game.correctPlacement) { _, newValue in
            if newValue != nil && !hardMode {
                SoundManager.shared.playFlowerPlaced()
                HapticsManager.shared.hapticFlowerPlaced()
            }
        }
    }

    // MARK: - Subviews

    private var headerBar: some View {
        HStack {
            Text(game.puzzle.difficulty.label)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))

            Spacer()

            Button {
                confirmClear = true
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(.subheadline))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
            }
            .disabled(game.isSolved)
            .confirmationDialog("Start this puzzle over?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear the board", role: .destructive) {
                    withAnimation(.easeInOut(duration: 0.25)) { game.clearBoard() }
                    HapticsManager.shared.hapticDigMark()
                }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("Marks and flowers are cleared. The timer keeps going.")
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showRules.toggle() }
            } label: {
                Image(systemName: showRules ? "eye.fill" : "eye.slash")
                    .font(.system(.subheadline))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
            }

            Label(timeString, systemImage: "clock")
                .font(.system(.subheadline, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
        }
    }

    private var rulesBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                ruleChip("1 per row", icon: "arrow.left.and.right")
                ruleChip("1 per column", icon: "arrow.up.and.down")
                ruleChip("1 per color", icon: "square.grid.2x2.fill")
            }
            HStack {
                ruleChip("Plants can't touch — not even diagonally", icon: "hand.raised.fill")
            }
        }
    }

    private func ruleChip(_ text: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(.caption2, design: .rounded))
            Text(text)
                .font(.system(.caption, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Color(red: 0.40, green: 0.30, blue: 0.20))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(red: 0.92, green: 0.88, blue: 0.82))
        )
    }

    private func grid(cellSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<game.puzzle.size, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<game.puzzle.size, id: \.self) { col in
                        let coord = CellCoord(row: row, col: col)
                        let isFlower = game.cellStates[row][col] == .flower
                        CellView(
                            state:      game.cellStates[row][col],
                            regionID:   game.puzzle.regions[row][col],
                            isConflict: game.conflicts.contains(coord),
                            isCorrect:  (isFlower && !hardMode) ? game.puzzle.solution[row][col] == 1 : nil,
                            size:       cellSize,
                            popAnimation: !hardMode && game.correctPlacement == coord,
                            marker:     PuzzleMarker.parse(winningMarker)
                        )
                        // Double tap = guess (plant a flower). Single tap = rule the
                        // square out. The count:2 gesture is declared first so SwiftUI
                        // waits out the double-tap window before firing a single tap —
                        // two slow taps stay two single taps, never a guess.
                        .onTapGesture(count: 2) {
                            let willPlace = game.cellStates[row][col] != .flower
                            game.guess(coord)
                            // Thorns mode: identical feedback for every placement,
                            // so sound can't leak whether the guess was right.
                            if hardMode && willPlace && !game.isSolved {
                                SoundManager.shared.playFlowerPlaced()
                                HapticsManager.shared.hapticFlowerPlaced()
                            }
                        }
                        .onTapGesture(count: 1) {
                            let wasEmpty = game.cellStates[row][col] == .empty
                            game.toggleMark(coord)
                            if wasEmpty {
                                SoundManager.shared.playDigMark()
                                HapticsManager.shared.hapticDigMark()
                            }
                        }
                    }
                }
            }
        }
    }

    private var winOverlay: some View {
        ZStack {
            Color(red: 0.97, green: 0.95, blue: 0.90)
                .ignoresSafeArea()

            // Scrolls when large Dynamic Type sizes make the content taller than
            // the screen — otherwise SwiftUI compresses the chips and truncates text.
            ScrollView {
            VStack(spacing: 16) {
                Text("☀️")
                    .font(.system(size: 72))

                Text("Puzzle Solved!")
                    .font(.system(.title, design: .rounded).bold())
                    .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))

                Text(timeString)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                    .monospacedDigit()
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color(red: 0.72, green: 0.55, blue: 0.35).opacity(0.15))
                    )

                if playerData.lastSolveWasPersonalBest {
                    HStack(spacing: 6) {
                        Image(systemName: "trophy.fill")
                        Text("New personal best!")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(.subheadline, design: .rounded).bold())
                    .foregroundStyle(Color(red: 0.55, green: 0.40, blue: 0.10))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(Color(red: 0.98, green: 0.80, blue: 0.30).opacity(0.30))
                    )
                    .transition(.scale.combined(with: .opacity))
                }

                if playerData.lastSolveWasFlawless {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                        Text(hardMode ? "Flawless — in Thorns!" : "Flawless — no wrong guesses")
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    .font(.system(.subheadline, design: .rounded).bold())
                    .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.14))
                    )
                    .transition(.scale.combined(with: .opacity))
                }

                // The desire loop: a seed choice when one is due, the planted
                // confirmation right after choosing, or the watering-can meter.
                if let offer = playerData.pendingSeedOffer {
                    SeedOfferView(offer: offer) { choose($0, from: offer) }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else if let planted = plantedSeed {
                    plantedConfirmation(planted)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else if playerData.winsToday > 1 {
                    WateringCanMeter(fill: playerData.meterFill,
                                     goal: playerData.meterGoal,
                                     winsLeft: playerData.winsUntilNextSeed)
                }

                VStack(spacing: 10) {
                    if isDaily {
                        // Daily is one-per-day — just return to the garden/home.
                        Button {
                            playerData.resolvePendingSeedOffer()
                            GameSession.shared.end()
                            dismiss()
                        } label: {
                            primaryButtonLabel(Text("Continue"))
                        }
                    } else {
                        // Free Play (unlimited with Full Access) — keep the player going without a trip
                        // home. The size chip beside the button switches grids in place.
                        HStack(spacing: 10) {
                            Button { loadNextPuzzle() } label: {
                                primaryButtonLabel(
                                    Group {
                                        if isLoadingNext {
                                            ProgressView().tint(.white)
                                        } else if !store.canStartFreePlay {
                                            Text("Unlock Free Play")
                                        } else {
                                            Text("Next Puzzle")
                                        }
                                    }
                                )
                            }
                            .disabled(isLoadingNext)
                            .sheet(isPresented: $showPaywall) { PaywallView() }

                            Menu {
                                Picker("Grid size", selection: $nextSize) {
                                    ForEach(GridSize.allCases, id: \.self) { size in
                                        Text(size.label).tag(size)
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(nextSize.label)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(.caption2).weight(.semibold))
                                }
                                .font(.system(.headline, design: .rounded))
                                .foregroundStyle(Color(red: 0.25, green: 0.50, blue: 0.28))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.12))
                                )
                            }
                            .accessibilityLabel("Next puzzle size, \(nextSize.label)")
                        }

                        Button {
                            playerData.resolvePendingSeedOffer()
                            GameSession.shared.end()
                            dismiss()
                        } label: {
                            secondaryButtonLabel(Text("Back to Home"))
                        }
                    }

                    Button {
                        showShare = true
                    } label: {
                        secondaryButtonLabel(Label("Share Result", systemImage: "square.and.arrow.up"))
                    }
                    .disabled(shareImage == nil)
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
            }
            .padding(32)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: plantedSeed)
            .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// Plant the tapped seed and flip to the confirmation moment.
    private func choose(_ option: SeedOption, from offer: SeedOffer) {
        plantedSeed = option
        playerData.plantSeed(option)
        askForReviewIfEarned()
        SoundManager.shared.playFlowerPlaced()
        HapticsManager.shared.hapticFlowerPlaced()
    }

    /// Ask for a rating at a happy moment: a seed just went in, three or more wins deep.
    private func askForReviewIfEarned() {
        guard !hasRequestedReview, playerData.stats.totalSolved >= 3 else { return }
        hasRequestedReview = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            requestReview()
        }
    }

    /// The reward chip doubles as the deep link to the payoff: tapping it jumps to
    /// the Garden tab and flies the camera to the area the seed landed in.
    private func plantedConfirmation(_ seed: SeedOption) -> some View {
        Button {
            let area = playerData.lastPlantedAreaIndex
            GameSession.shared.end()
            dismiss()
            AppNavigation.shared.openGarden(focusingArea: area)
        } label: {
            HStack(spacing: 10) {
                SeedArtView(assetBase: seed.assetBase, emoji: seed.emoji, sideLength: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(seed.isRare
                         ? "Golden \(SpeciesName.displayName(for: seed.assetBase).lowercased()) planted!"
                         : "\(SpeciesName.displayName(for: seed.assetBase)) planted!")
                        .font(.system(.subheadline, design: .rounded).bold())
                        .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                    HStack(spacing: 3) {
                        Text("See it in your garden")
                        Image(systemName: "chevron.right")
                            .font(.system(.caption2).weight(.semibold))
                    }
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                }
                if seed.isRare {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Garden.gold)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(seed.isRare
                          ? Garden.gold.opacity(0.18)
                          : Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.12))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Drag gesture

    private func dragGesture(cellSize: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                let col = Int(value.location.x / cellSize)
                let row = Int(value.location.y / cellSize)
                let n   = game.puzzle.size
                guard row >= 0, row < n, col >= 0, col < n else { return }
                let coord = CellCoord(row: row, col: col)
                let willMark = !game.isSolved && game.cellStates[row][col] == .empty
                game.dragMark(coord)
                if willMark {
                    SoundManager.shared.playDigMark()
                    HapticsManager.shared.hapticDigMark()
                }
            }
    }

    // MARK: - Helpers

    private var timeString: String {
        let m = game.elapsedSeconds / 60
        let s = game.elapsedSeconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private func triggerShake() {
        withAnimation { conflictTrigger.toggle() }
    }

    // MARK: - Win wiring & "next puzzle"

    /// Wires a game's fire-once win callback. Captures the specific instance (not the `@State`)
    /// so it stays correct after `startGame` swaps in a new game. See gotcha #2 in HANDOFF.
    private func wireWin(_ g: GameState) {
        g.onWin = { [weak g, isDaily, playerData] in
            guard let g else { return }
            playerData.recordSolve(
                difficulty: g.puzzle.difficulty,
                solveTime: TimeInterval(g.elapsedSeconds),
                isDaily: isDaily,
                flawless: g.mistakes == 0,
                // "Solved in Thorns" = the mode was on at the moment of the win.
                thorns: UserDefaults.standard.bool(forKey: "hardMode")
            )
            if !isDaily { StoreManager.shared.recordFreePlaySolve() }
            SoundManager.shared.playSolve()
            HapticsManager.shared.hapticSolve()
        }
    }

    /// Swaps in a fresh puzzle in place — dismisses the win overlay (new game starts unsolved)
    /// and starts a new timer, no trip back to Home.
    private func startGame(with puzzle: Puzzle) {
        let next = GameState(puzzle: puzzle)
        wireWin(next)
        shareImage = nil
        plantedSeed = nil
        game = next
        GameSession.shared.replace(next)   // keep Home's Resume pointing at the live board
        game.startTimer()
    }

    /// Generates the next Free Play puzzle at the chosen size (off the main thread — banked 9×9 is
    /// instant, smaller sizes generate live) and swaps it in.
    private func loadNextPuzzle() {
        guard store.canStartFreePlay else {
            showPaywall = true
            return
        }
        playerData.resolvePendingSeedOffer()
        let difficulty = nextSize
        isLoadingNext = true
        Task.detached(priority: .userInitiated) {
            let seed = UInt64(Date().timeIntervalSince1970 * 1000)
            let puzzle = PuzzleGenerator.generate(difficulty: difficulty, seed: seed)
            await MainActor.run {
                isLoadingNext = false
                if let puzzle { startGame(with: puzzle) }
            }
        }
    }

    // MARK: - Win-overlay button styles

    private func primaryButtonLabel(_ content: some View) -> some View {
        content
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(red: 0.25, green: 0.50, blue: 0.28))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func secondaryButtonLabel(_ content: some View) -> some View {
        content
            .font(.system(.subheadline, design: .rounded).bold())
            .foregroundStyle(Color(red: 0.25, green: 0.50, blue: 0.28))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.25, green: 0.50, blue: 0.28).opacity(0.12))
            )
    }
}

// MARK: - Shake modifier

private struct ShakeModifier: ViewModifier, Animatable {
    var trigger: Bool
    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onChange(of: trigger) { _, _ in
                Task {
                    for delta: CGFloat in [8, -8, 6, -6, 4, -4, 0] {
                        try? await Task.sleep(nanoseconds: 40_000_000)
                        withAnimation(.easeInOut(duration: 0.04)) { offset = delta }
                    }
                }
            }
    }
}

#Preview {
    let regions: [[Int]] = [
        [0, 0, 1, 1, 1],
        [0, 0, 1, 2, 2],
        [0, 3, 3, 2, 2],
        [4, 3, 3, 3, 2],
        [4, 4, 4, 4, 4],
    ]
    let empty    = Array(repeating: Array(repeating: 0, count: 5), count: 5)
    var solution = empty
    _ = QueensSolver.solve(&solution, regions)
    let puzzle   = Puzzle(grid: empty, regions: regions, solution: solution, difficulty: .five)
    return NavigationStack { GameView(game: GameState(puzzle: puzzle), playerData: PlayerData.shared) }
}
