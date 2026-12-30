import SwiftUI
import StoreKit

/// The puzzle: a card board pinned to the sunlit wall, played for one flower.
struct GameView: View {
    @State private var game: GameState
    @State private var conflictTrigger = false   // drives shake animation
    @State private var shareImage: UIImage?
    @State private var showShare = false
    @State private var isLoadingNext = false      // generating the next Free Play puzzle
    /// The board gets a moment to smile before the win card covers it.
    @State private var showWinCard = false
    @State private var confirmClear = false
    @State private var showPaywall = false
    @State private var nextFailed = false
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("showRules") private var showRules = true
    /// Grid size for the next Free Play puzzle, shared with the garden's flower cards.
    @AppStorage("freePlaySize") private var nextSize: GridSize = .five
    // Thorns mode: hide solution-based feedback (wrong-✗, shake, correct-pop).
    // Generation fairness is untouched — every board stays no-guess solvable.
    @AppStorage("hardMode") private var hardMode = false

    /// The rating prompt is requested once, after the third win or later.
    @AppStorage("hasRequestedReview") private var hasRequestedReview = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    private let store = StoreManager.shared

    private var isDaily: Bool { game.isDaily }
    var playerData: PlayerData

    /// Takes an existing GameState (owned by `GameSession`) so an in-progress board
    /// survives leaving the screen and can be resumed from Home.
    init(game: GameState, playerData: PlayerData) {
        _game = State(initialValue: game)
        self.playerData = playerData
    }

    var body: some View {
        // Top-level ZStack so win state is read at body scope — not inside
        // GeometryReader, whose content closure may be re-invoked outside the
        // Observation tracking context, causing the win card to silently skip.
        ZStack {
            PaperWall()
            VStack(spacing: 12) {
                headerBar
                if showRules { rulesBar.transition(.opacity) }
                Spacer(minLength: 0)
                board
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .accessibilityHidden(showWinCard)

            if showWinCard {
                WinView(game: game, isDaily: isDaily, playerData: playerData, nextSize: $nextSize,
                        isLoadingNext: isLoadingNext, canShare: shareImage != nil,
                        watchItGrow: watchItGrow, next: loadNextPuzzle, share: { showShare = true }, leave: leave)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.82), value: showWinCard)
        .sheet(isPresented: $showShare) {
            if let img = shareImage {
                ShareSheet(items: [img, "Play Puzzle Garden", AppLinks.appStore])
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear {
            wireWin(game)
            game.startTimer()
        }
        .onDisappear { game.stopTimer() }
        // Only time spent looking at the board counts.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { game.startTimer() } else { game.stopTimer() }
        }
        .alert("That board didn't work out", isPresented: $nextFailed) {
            Button("Try again") { loadNextPuzzle() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("We couldn't make a puzzle this time. It's rare, and trying again usually does it.")
        }
        .task(id: game.showWin) {
            guard game.showWin else { return }
            shareImage = ShareCardView(puzzle: game.puzzle, elapsedSeconds: game.elapsedSeconds, isDaily: isDaily, species: game.species).rendered()
            try? await Task.sleep(for: .seconds(showWinCard ? 0 : 1.5))
            guard !Task.isCancelled else { return }
            showWinCard = true
            await askForReviewIfEarned()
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

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: { PaperIcon(systemName: "xmark") }
                .accessibilityLabel("Leave puzzle")
                .accessibilityHint("Your board is kept so you can carry on later")

            HStack(spacing: 8) {
                PaperFace(game.species, game.isSolved ? .delighted : .content).frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 0) {
                    Text(playingFor)
                        .font(Paper.label(.subheadline)).lineLimit(1).minimumScaleFactor(0.5)
                        .accessibilityLabel(isDaily ? "Today, for \(game.species.name)" : "For \(game.species.name)")
                    Text(timeString).font(Paper.text(.footnote)).monospacedDigit().foregroundStyle(Paper.inkSoft)
                        .accessibilityLabel("Time \(timeString)")
                }
                .foregroundStyle(Paper.ink)
                Spacer(minLength: 0)
            }
            .dynamicTypeSize(...Paper.largestLettering)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .paperCard(corner: 16, seed: 4, lift: 0.6)
            .accessibilityElement(children: .combine)

            Button { confirmClear = true } label: { PaperIcon(systemName: "arrow.counterclockwise") }
                .accessibilityLabel("Start over")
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

            Button { withAnimation(.easeInOut(duration: 0.2)) { showRules.toggle() } } label: {
                PaperIcon(systemName: showRules ? "lightbulb.fill" : "lightbulb")
            }
            .accessibilityLabel(showRules ? "Hide rules" : "Show rules")
        }
    }

    /// Just the name when text is large, so it isn't cut short.
    private var playingFor: String {
        let name = game.species.name
        return typeSize.isAccessibilitySize ? name : isDaily ? "Today, for \(name)" : "For \(name)"
    }

    /// The board needs the room, so large text gets the rule in fewer words. Never cut short.
    private var rulesBar: some View {
        VStack(spacing: 4) {
            Text("One in every row, column and color.")
            Text(typeSize.isAccessibilitySize ? "None may touch, even diagonally."
                                              : "They can't stand each other, so none may touch, not even diagonally.")
        }
        .font(Paper.text(.footnote))
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .foregroundStyle(Paper.ink)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14).padding(.vertical, 9)
        .paperCard(Paper.creamDeep, corner: 14, seed: 6, lift: 0.4)
    }

    // MARK: - Board

    private var board: some View {
        GeometryReader { geo in
            let margin: CGFloat = 9
            let available = min(geo.size.width, geo.size.height) - margin * 2
            let cellSize  = available / CGFloat(game.puzzle.size)

            grid(cellSize: cellSize)
                .gesture(dragGesture(cellSize: cellSize))
                .frame(width: available, height: available)
                .padding(margin)
                .paperCard(corner: 20, seed: 2, lift: 1.4)
                .modifier(ShakeModifier(trigger: conflictTrigger))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 640)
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
                            species:    game.species,
                            smiling:    game.isSolved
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
                        .accessibilityElement()
                        .accessibilityLabel(cellLabel(coord))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { game.toggleMark(coord) }
                        .accessibilityAction(named: isFlower ? "Lift \(game.species.name)" : "Plant \(game.species.name)") { game.guess(coord) }
                    }
                }
            }
        }
    }

    private func cellLabel(_ c: CellCoord) -> String {
        let place = "Row \(c.row + 1), column \(c.col + 1), \(regionColorNames[game.puzzle.regions[c.row][c.col] % regionColorNames.count])"
        switch game.cellStates[c.row][c.col] {
        case .empty:  return place
        case .marked: return place + ", ruled out"
        case .flower:
            let wrong = !hardMode && game.puzzle.solution[c.row][c.col] != 1
            return place + (wrong ? ", wrong guess" : ", \(game.species.name)")
        }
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
        String(format: "%d:%02d", game.elapsedSeconds / 60, game.elapsedSeconds % 60)
    }

    private func triggerShake() {
        withAnimation { conflictTrigger.toggle() }
    }

    /// Ask for a rating at a happy moment, three or more wins deep.
    private func askForReviewIfEarned() async {
        guard !hasRequestedReview, playerData.stats.totalSolved >= 3 else { return }
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        hasRequestedReview = true
        requestReview()
    }

    // MARK: - Win wiring & "next puzzle"

    /// Wires a game's fire-once win callback. Captures the specific instance (not the `@State`)
    /// so it stays correct after `startGame` swaps in a new game. See gotcha #2 in HANDOFF.
    private func wireWin(_ g: GameState) {
        g.onWin = { [weak g, playerData] in
            guard let g else { return }
            playerData.recordSolve(
                difficulty: g.puzzle.difficulty,
                solveTime: TimeInterval(g.elapsedSeconds),
                dailyDate: g.dailyDate,
                species: g.species,
                flawless: g.mistakes == 0,
                // "Solved in Thorns" = the mode was on at the moment of the win.
                thorns: UserDefaults.standard.bool(forKey: "hardMode")
            )
            if !g.isDaily { StoreManager.shared.recordFreePlaySolve() }
            SoundManager.shared.playSolve()
            HapticsManager.shared.hapticSolve()
        }
    }

    private func watchItGrow() {
        AppNavigation.shared.openGarden(focusing: game.species)
        leave()
    }

    private func leave() {
        GameSession.shared.end(game)
        dismiss()
    }

    /// Swaps in a fresh puzzle in place — puts the win card away and starts a new timer,
    /// no trip back to Home.
    private func startGame(with puzzle: Puzzle, for species: HillSpecies) {
        let next = GameState(puzzle: puzzle, species: species)
        // False if they left while it was being made. Then it's nobody's puzzle.
        guard GameSession.shared.replace(game, with: next) else { return }
        wireWin(next)
        shareImage = nil
        showWinCard = false
        game = next
        game.startTimer()
    }

    /// Generates the next Free Play puzzle at the chosen size (off the main thread — banked 9×9 is
    /// instant, smaller sizes generate live) and swaps it in. Stays with the same flower until its
    /// patch is full, then moves on to whoever has had least attention.
    private func loadNextPuzzle() {
        guard store.canStartFreePlay else {
            showPaywall = true
            return
        }
        let difficulty = nextSize
        let hill = playerData.hill
        let species = hill.patch(game.species).isFull ? hill.neediest : game.species
        isLoadingNext = true
        Task.detached(priority: .userInitiated) {
            let puzzle = GameLauncher.board(size: difficulty, seed: GameLauncher.freshSeed())
            await MainActor.run {
                isLoadingNext = false
                if let puzzle { startGame(with: puzzle, for: species) }
                else if GameSession.shared.game === game { nextFailed = true }
            }
        }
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
    return GameView(game: GameState(puzzle: puzzle, species: .pear), playerData: PlayerData.shared)
}
