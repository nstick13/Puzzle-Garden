import Foundation
import Observation
import SwiftUI

enum CellState: Equatable {
    case empty
    case marked   // trowel / dig mark
    case flower   // placed queen
}

struct CellCoord: Hashable {
    let row: Int
    let col: Int
}

/// Holds the in-progress game across navigation so backing out of GameView (to check
/// the garden, say) never discards the board. The timer already pauses off-screen via
/// GameView's onDisappear; this keeps the state itself alive for Home's Resume button.
/// In-memory only: an app relaunch starts fresh.
@Observable
final class GameSession {
    static let shared = GameSession()

    private(set) var game: GameState?
    private(set) var isDaily = false
    /// The calendar day a daily session was started, so a stale daily from
    /// yesterday is never resumed as today's.
    private(set) var dailyDate: String?

    /// The game worth resuming: started, not yet solved (and, for dailies, still today's).
    var resumable: GameState? {
        guard let game, !game.isSolved else { return nil }
        if isDaily && dailyDate != PlayerData.todayString() { return nil }
        return game
    }

    /// Begin a fresh session, replacing (and stopping) any previous one.
    func start(puzzle: Puzzle, isDaily: Bool, species: HillSpecies) -> GameState {
        game?.stopTimer()
        let g = GameState(puzzle: puzzle, species: species)
        game = g
        self.isDaily = isDaily
        dailyDate = isDaily ? PlayerData.todayString() : nil
        return g
    }

    /// Swap in a new game mid-session ("Next Puzzle" in Free Play).
    func replace(_ g: GameState) {
        game?.stopTimer()
        game = g
    }

    /// The session is over (won and dismissed) — nothing left to resume.
    func end() {
        game?.stopTimer()
        game = nil
    }
}

@Observable
final class GameState: Identifiable, Hashable {
    let puzzle: Puzzle
    /// Who this puzzle is played for: the one flower on the board, and the patch a win grows.
    let species: HillSpecies
    var cellStates: [[CellState]]
    var conflicts: Set<CellCoord> = []
    var isSolved = false
    var showWin = false
    var elapsedSeconds = 0
    var wrongPlacement = false
    var correctPlacement: CellCoord?
    /// Wrong guesses over the whole attempt (clearBoard doesn't reset it — same
    /// attempt, so a restart can't be used to farm flawless solves). Zero at win
    /// means a flawless solve for the mastery track.
    private(set) var mistakes = 0
    var onWin: (() -> Void)?

    private var timer: Timer?

    init(puzzle: Puzzle, species: HillSpecies = .marigold) {
        self.puzzle = puzzle
        self.species = species
        cellStates = Array(
            repeating: Array(repeating: .empty, count: puzzle.size),
            count: puzzle.size
        )
    }

    // MARK: - Timer

    func startTimer() {
        // A solved board's time is final — returning to the win screen (tab away
        // and back) must never restart the clock.
        guard timer == nil, !isSolved else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.elapsedSeconds += 1
        }
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Interactions

    /// Single tap — rule a square *out*. Toggles the dig mark on/off, and also
    /// clears a flower back to empty. Never plants a flower: only a true double
    /// tap (`guess`) does that, so a slow second tap can't be mistaken for a guess.
    func toggleMark(_ coord: CellCoord) {
        guard !isSolved else { return }
        switch cellStates[coord.row][coord.col] {
        case .empty:  cellStates[coord.row][coord.col] = .marked
        case .marked: cellStates[coord.row][coord.col] = .empty
        case .flower: cellStates[coord.row][coord.col] = .empty
        }
        refreshState()
    }

    /// Double tap — the only "guess". Plants a flower, or lifts one already there.
    func guess(_ coord: CellCoord) {
        guard !isSolved else { return }
        if cellStates[coord.row][coord.col] == .flower {
            cellStates[coord.row][coord.col] = .empty
        } else {
            cellStates[coord.row][coord.col] = .flower
            checkWrongPlacement(coord)
        }
        refreshState()
    }

    /// Paints a dig mark while dragging — skips cells that already have flowers.
    func dragMark(_ coord: CellCoord) {
        guard !isSolved, cellStates[coord.row][coord.col] == .empty else { return }
        cellStates[coord.row][coord.col] = .marked
    }

    /// Start over on the same board: clears every mark and flower. The timer keeps
    /// counting — it's the same attempt, so a restart can't be used to farm fast times.
    func clearBoard() {
        guard !isSolved else { return }
        cellStates = Array(
            repeating: Array(repeating: .empty, count: puzzle.size),
            count: puzzle.size
        )
        conflicts = []
        correctPlacement = nil
    }

    // MARK: - Internal

    private func checkWrongPlacement(_ coord: CellCoord) {
        if puzzle.solution[coord.row][coord.col] != 1 {
            wrongPlacement.toggle()
            mistakes += 1
            correctPlacement = nil
        } else {
            correctPlacement = coord
        }
    }

    private func refreshState() {
        updateConflicts()
        checkWin()
    }

    private func updateConflicts() {
        let n = puzzle.size
        var flowers: [CellCoord] = []
        for r in 0..<n {
            for c in 0..<n where cellStates[r][c] == .flower {
                flowers.append(CellCoord(row: r, col: c))
            }
        }

        var bad = Set<CellCoord>()
        for i in 0..<flowers.count {
            for j in (i + 1)..<flowers.count {
                let a = flowers[i], b = flowers[j]
                let violates =
                    a.row == b.row ||
                    a.col == b.col ||
                    puzzle.regions[a.row][a.col] == puzzle.regions[b.row][b.col] ||
                    (abs(a.row - b.row) == 1 && abs(a.col - b.col) == 1)
                if violates { bad.insert(a); bad.insert(b) }
            }
        }
        conflicts = bad
    }

    // Identity-based Hashable so GameState can drive navigationDestination(item:).
    static func == (lhs: GameState, rhs: GameState) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }

    private func checkWin() {
        let n = puzzle.size
        // Easy mode: the puzzle is solved once every correct cell (the unique solution)
        // holds a flower. Incorrect guesses render as a red ✗ and never block the win —
        // the player is not required to clear them first.
        for r in 0..<n {
            for c in 0..<n where puzzle.solution[r][c] == 1 {
                if cellStates[r][c] != .flower { return }
            }
        }
        stopTimer()
        isSolved = true
        showWin = true
        onWin?()
    }
}
