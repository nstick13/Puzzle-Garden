import Testing
import Foundation
@testable import Puzzle_Garden

@MainActor
struct HillGardenTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func winningGrowsOnlyThatPatchAndStopsWhenFull() {
        let g = HillGarden(); g.clock = .day
        let tulips = g.patch(.tulip).blooms, daisies = g.patch(.daisy).blooms
        g.win(for: .tulip, now: now)
        #expect(g.patch(.tulip).blooms == tulips + HillGarden.bloomsPerWin)
        #expect(g.patch(.daisy).blooms == daisies)
        #expect(g.mood(of: .tulip, date: now.addingTimeInterval(1)) == .delighted)
        #expect(g.mood(of: .marigold, date: now.addingTimeInterval(2)) == .lookRight)
        for _ in 0..<20 { g.win(for: .tulip, now: now) }
        #expect(g.patch(.tulip).blooms == HillPatch.fullSize)
    }

    @Test func absenceNeverShrinksAnythingAndEndsHappy() {
        let g = HillGarden(); g.clock = .day
        let before = g.patches
        g.setAway(true, now: now)
        #expect(HillSpecies.allCases.allSatisfy { g.mood(of: $0, date: now) == .asleep })
        g.setAway(false, now: now)
        #expect(g.mood(of: .marigold, date: now.addingTimeInterval(2)) == .sulking)
        #expect(HillSpecies.allCases.allSatisfy { g.mood(of: $0, date: now.addingTimeInterval(4.5)) == .delighted })
        #expect(g.patches == before)
    }

    @Test func areasOpenInOrder() {
        let g = HillGarden()
        #expect(g.isReached(.flowerbeds) && !g.isReached(.orchard))
        g.reachNextArea()
        #expect(g.isReached(.orchard) && !g.isReached(.pond))
        for _ in 0..<9 { g.reachNextArea() }
        #expect(g.isReached(.meadow))
    }

    @Test func nightSleepsAndTapsPeek() {
        let g = HillGarden(); g.clock = .night
        #expect(g.mood(of: .daisy, date: now) == .asleep)
        g.greet(.daisy, now: now)
        #expect(g.mood(of: .daisy, date: now.addingTimeInterval(1)) == .content)
    }
}
