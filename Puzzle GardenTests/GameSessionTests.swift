import Testing
import Foundation
@testable import Puzzle_Garden

@MainActor
struct GameSessionTests {
    private func puzzle() throws -> Puzzle { try #require(PuzzleGenerator.generate(difficulty: .five, seed: 7)) }

    @Test func dailyAndFreePlayBothStayPaused() throws {
        let s = GameSession(), p = try puzzle()
        let free = s.start(puzzle: p, dailyDate: nil, species: .rose)
        let daily = s.start(puzzle: p, dailyDate: PlayerData.todayString(), species: .tulip)
        #expect(s.resumable === daily && s.resumableIsDaily)
        s.end(daily)
        #expect(s.resumable === free && !s.resumableIsDaily)
        #expect(s.resume(daily: false) === free)
        #expect(!s.isDaily)
        s.end(free)
        #expect(s.resumable == nil)
    }

    @Test func aPausedDailyWaitsBehindFreePlay() throws {
        let s = GameSession(), p = try puzzle()
        let daily = s.start(puzzle: p, dailyDate: PlayerData.todayString(), species: .tulip)
        let free = s.start(puzzle: p, dailyDate: nil, species: .rose)
        #expect(s.resumable === free)
        #expect(s.resume(daily: true) === daily && s.isDaily)
        #expect(s.pausedFree === free)
    }

    @Test func aStreakThatEndedIsNotShown() {
        var stats = PlayerStats(); stats.currentStreak = 4; stats.longestStreak = 4; stats.totalSolved = 9
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        func history(daysAgo n: Int) -> [String: DailyResult] {
            let key = PlayerData.dateFormatter().string(from: Calendar.current.date(byAdding: .day, value: -n, to: now)!)
            return [key: DailyResult(date: key, gridSize: .five, solveTime: 60, completed: true)]
        }
        #expect(DailyRun(stats: stats, history: history(daysAgo: 1), now: now) == .going(days: 4, solvedToday: false, longest: 4))
        #expect(DailyRun(stats: stats, history: history(daysAgo: 3), now: now) == .resting(everStarted: true))
    }
}
