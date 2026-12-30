import Foundation
import Observation

/// One way into a puzzle from anywhere: Home, or a flower in the garden. `ContentView`
/// presents whatever `current` holds, full screen.
@Observable
final class GameLauncher {
    static let shared = GameLauncher()

    var current: GameState?
    var showPaywall = false
    private(set) var isGenerating = false

    private var session: GameSession { .shared }
    private var player: PlayerData { .shared }

    /// Set when no board could be made, so the player hears about it and can try again.
    var failed: Request?

    struct Request {
        let seed: UInt64, size: GridSize, dailyDate: String?, species: HillSpecies
    }

    /// Today's puzzle, resuming it if it's already under way.
    func playDaily() {
        if let game = session.resume(daily: true) { current = game; return }
        // A replay earns nothing, so it's for a resident: tomorrow's newcomer stays a surprise.
        let species = player.isDailySolved() ? player.hill.neediest : player.hill.dailySpecies
        // The day is fixed now, so midnight can't come between the puzzle and its date.
        let today = PlayerData.todayString()
        make(Request(seed: DailyPuzzleManager.seed(for: today), size: .five, dailyDate: today, species: species))
    }

    /// A Free Play puzzle for one flower. Shows the paywall when the free ones are used up.
    func play(for species: HillSpecies, size: GridSize) {
        guard StoreManager.shared.canStartFreePlay else { showPaywall = true; return }
        make(Request(seed: Self.freshSeed(), size: size, dailyDate: nil, species: species))
    }

    func resume(daily: Bool) { current = session.resume(daily: daily) }

    func tryAgain(_ r: Request) {
        if r.dailyDate != nil { playDaily() } else { play(for: r.species, size: r.size) }
    }

    private func make(_ r: Request) {
        guard !isGenerating else { return }
        isGenerating = true
        Task.detached(priority: .userInitiated) {
            let puzzle = Self.board(size: r.size, seed: r.seed)
            await MainActor.run {
                self.isGenerating = false
                // They opened something else while waiting. Leave them to it.
                guard self.current == nil else { return }
                if let puzzle { self.current = self.session.start(puzzle: puzzle, dailyDate: r.dailyDate, species: r.species) }
                else { self.failed = r }
            }
        }
    }

    nonisolated static func freshSeed() -> UInt64 { UInt64(Date().timeIntervalSince1970 * 1000) }

    /// A few seeds in a fixed order, so an unlucky one never leaves the player with nothing,
    /// and everyone still gets the same daily.
    nonisolated static func board(size: GridSize, seed: UInt64,
                                  using generate: (GridSize, UInt64) -> Puzzle? = { PuzzleGenerator.generate(difficulty: $0, seed: $1) }) -> Puzzle? {
        for extra in 0..<4 {
            if let p = generate(size, seed &+ UInt64(extra) &* 1_000_000_007) { return p }
        }
        return nil
    }
}
