import Testing
import Foundation
import StoreKit
import StoreKitTest
@testable import Puzzle_Garden

/// One test for each way the 3.0 review found a player could lose something.
@MainActor
struct SavingTests {
    private func folder() throws -> URL {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        return f
    }
    private func win(_ p: PlayerData, _ s: HillSpecies = .marigold, daily: String? = nil) {
        p.recordSolve(difficulty: .five, solveTime: 60, dailyDate: daily, species: s)
    }
    private func main(_ f: URL) -> URL { f.appendingPathComponent("player_data.json") }

    @Test func aGardenComesBackAfterARelaunch() throws {
        let f = try folder()
        win(PlayerData(folder: f))
        let again = PlayerData(folder: f)
        #expect(again.hill.patch(.marigold).blooms == 2 && again.stats.totalSolved == 1 && again.saveProblem == nil)
    }

    @Test func aDamagedSaveIsKeptAndTheSpareIsUsed() throws {
        let f = try folder()
        win(PlayerData(folder: f))
        _ = PlayerData(folder: f)                         // a good launch makes the spare
        let broken = Data("{\"stats\": oops".utf8)
        try broken.write(to: main(f))

        let p = PlayerData(folder: f)
        #expect(p.saveProblem == .usedBackup)
        #expect(p.hill.patch(.marigold).blooms == 2)
        win(p)
        let aside = try FileManager.default.contentsOfDirectory(at: f, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.contains("damaged") }
        #expect(aside.count == 1)
        #expect(try Data(contentsOf: #require(aside.first)) == broken)
        #expect(PlayerData(folder: f).hill.patch(.marigold).blooms == 4)
    }

    @Test func aDamagedSaveWithNoSpareIsStillKept() throws {
        let f = try folder(), broken = Data("nonsense".utf8)
        try broken.write(to: main(f))
        let p = PlayerData(folder: f)
        #expect(p.saveProblem == .startedOver)
        win(p)
        let aside = try FileManager.default.contentsOfDirectory(at: f, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.contains("damaged") }
        #expect(aside.count == 1)
        #expect(try Data(contentsOf: #require(aside.first)) == broken)
    }

    /// The file is there but won't open (a locked phone, say). It must not be written over.
    @Test func aSaveThatCannotBeOpenedIsLeftAloneUntilItCan() throws {
        let f = try folder()
        win(PlayerData(folder: f), daily: "2026-12-01")
        let good = try Data(contentsOf: main(f))
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: main(f).path)
        let p = PlayerData(folder: f)
        win(p)
        #expect(p.saveProblem == .notSaved)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: main(f).path)
        #expect(try Data(contentsOf: main(f)) == good)
        p.wake()
        #expect(p.hill.patch(.marigold).blooms == 2 && p.dailyHistory["2026-12-01"] != nil && p.saveProblem == nil)
    }

    @Test func aFailedWriteIsReportedAndTriedAgain() throws {
        let f = try folder(), p = PlayerData(folder: f)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: f.path)
        win(p)
        #expect(p.saveProblem == .notSaved)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: f.path)
        p.wake()
        #expect(p.saveProblem == nil)
        #expect(PlayerData(folder: f).stats.totalSolved == 1)
    }

    // MARK: Midnight

    @Test func aDailyFinishedAfterMidnightLeavesTheNewDayAlone() throws {
        let p = PlayerData(folder: try folder())
        let day = PlayerData.dateFormatter(), today = PlayerData.todayString()
        let yesterday = day.string(from: Calendar.current.date(byAdding: .day, value: -1, to: .now)!)
        win(p, daily: yesterday)
        #expect(!p.isDailySolved() && p.dailyHistory[yesterday] != nil)
        win(p, daily: today)
        #expect(p.isDailySolved() && p.stats.currentStreak == 2)
        // The same day twice earns nothing, and an old day can't disturb the streak.
        win(p, daily: today)
        #expect(p.lastOutcome == nil && p.stats.totalSolved == 2)
        win(p, daily: "2026-01-01")
        #expect(p.stats.currentStreak == 2)
    }

    @Test func datesInOtherNumeralsAreUnderstood() throws {
        let f = try folder(), p = PlayerData(folder: f)
        win(p, daily: "2026-12-29")
        var text = try String(contentsOf: main(f), encoding: .utf8)
        text = text.replacing("2026-12-29", with: "٢٠٢٦-١٢-٢٩")
        try text.write(to: main(f), atomically: true, encoding: .utf8)
        #expect(PlayerData(folder: f).dailyHistory["2026-12-29"]?.date == "2026-12-29")
        #expect(PlayerData.todayString().allSatisfy { $0.isASCII })
    }

    @Test func theDailySeedHasNotChanged() {
        #expect(DailyPuzzleManager.seed(for: "2026-12-30") == 20_261_230)
    }
}

@MainActor
struct NextPuzzleTests {
    private func puzzle() throws -> Puzzle { try #require(PuzzleGenerator.generate(difficulty: .five, seed: 7)) }

    /// Win Free Play, tap Next, leave, open the daily: the late board must not land on it.
    @Test func aLateNextPuzzleCannotReplaceTheDaily() throws {
        let s = GameSession(), p = try puzzle()
        let daily = s.start(puzzle: p, dailyDate: PlayerData.todayString(), species: .tulip)
        let won = s.start(puzzle: p, dailyDate: nil, species: .rose)
        s.end(won)
        #expect(s.resume(daily: true) === daily)
        #expect(!s.replace(won, with: GameState(puzzle: p, species: .rose)))
        #expect(s.pausedDaily === daily && s.pausedFree == nil)
    }

    @Test func nextPuzzleTakesOverWhileYouWait() throws {
        let s = GameSession(), p = try puzzle()
        let won = s.start(puzzle: p, dailyDate: nil, species: .rose), next = GameState(puzzle: p, species: .rose)
        #expect(s.replace(won, with: next))
        #expect(s.game === next)
    }

    @Test func anUnluckySeedTriesOthersAndThenGivesUp() throws {
        let p = try puzzle()
        var tried: [UInt64] = []
        #expect(GameLauncher.board(size: .five, seed: 5) { _, s in tried.append(s); return tried.count == 3 ? p : nil } != nil)
        #expect(tried.count == 3 && tried[0] == 5 && Set(tried).count == 3)
        #expect(GameLauncher.board(size: .five, seed: 5) { _, _ in nil } == nil)
    }
}

/// Buys from Apple's local test store, using the same file as the run scheme.
///
/// Off unless STORE_TESTS=1: on the iOS 26.5 simulator that store fails with SKInternalErrorDomain 3
/// and then hangs (an Apple bug). Use a phone or a newer simulator:
///   TEST_RUNNER_STORE_TESTS=1 xcodebuild test ... -only-testing:"Puzzle GardenTests/StoreTests"
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["STORE_TESTS"] == "1"))
struct StoreTests {
    @Test(.timeLimit(.minutes(1))) func buyRestoreRefundAndApproval() async throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Puzzle Garden/Puzzle Garden.storekit")
        let session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState(); session.clearTransactions(); session.disableDialogs = true
        let store = StoreManager.shared, id = "com.puzzlegarden.fullaccess"

        #expect(await store.restore() == .nothingFound)
        #expect(!store.hasFullAccess)

        await store.purchase()
        #expect(store.hasFullAccess && store.canStartFreePlay && store.errorMessage == nil)
        #expect(await store.restore() == .restored)

        // Refunded while the app is open: locked again.
        let bought = try #require(session.allTransactions().first { $0.productIdentifier == id })
        try session.refundTransaction(identifier: bought.identifier)
        for _ in 0..<50 where store.hasFullAccess { try await Task.sleep(for: .milliseconds(100)) }
        #expect(!store.hasFullAccess)
        #expect(await store.restore() == .nothingFound)

        // A child asks, a parent approves.
        session.clearTransactions(); session.askToBuyEnabled = true
        await store.purchase()
        #expect(!store.hasFullAccess && store.notice != nil)
        let asked = try #require(session.allTransactions().first { $0.productIdentifier == id })
        try session.approveAskToBuyTransaction(identifier: asked.identifier)
        for _ in 0..<50 where !store.hasFullAccess { try await Task.sleep(for: .milliseconds(100)) }
        #expect(store.hasFullAccess)
        session.resetToDefaultState(); session.clearTransactions()
    }
}
