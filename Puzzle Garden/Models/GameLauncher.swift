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

    /// Today's puzzle, resuming it if it's already under way.
    func playDaily() {
        if let game = session.resume(daily: true) { current = game; return }
        // A replay earns nothing, so it's for a resident: tomorrow's newcomer stays a surprise.
        let species = player.isDailySolved() ? player.hill.neediest : player.hill.dailySpecies
        generate(seed: DailyPuzzleManager.todaySeed(), size: .five, isDaily: true, species: species)
    }

    /// A Free Play puzzle for one flower. Shows the paywall when the free ones are used up.
    func play(for species: HillSpecies, size: GridSize) {
        guard StoreManager.shared.canStartFreePlay else { showPaywall = true; return }
        generate(seed: UInt64(Date().timeIntervalSince1970 * 1000), size: size, isDaily: false, species: species)
    }

    func resume() { current = session.resume(daily: session.resumableIsDaily) }

    private func generate(seed: UInt64, size: GridSize, isDaily: Bool, species: HillSpecies) {
        guard !isGenerating else { return }
        isGenerating = true
        Task.detached(priority: .userInitiated) {
            let puzzle = PuzzleGenerator.generate(difficulty: size, seed: seed)
            await MainActor.run {
                self.isGenerating = false
                if let puzzle { self.current = self.session.start(puzzle: puzzle, isDaily: isDaily, species: species) }
            }
        }
    }
}
