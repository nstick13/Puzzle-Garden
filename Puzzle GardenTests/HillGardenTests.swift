import Testing
import Foundation
@testable import Puzzle_Garden

@MainActor
struct HillGardenTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func plant(_ base: String, golden: Bool = false) -> Collectible {
        Collectible(packageID: "garden", setID: "b", assetBase: base, emoji: "", tier: .sprig,
                    state: .complete, slot: 0, earnedDate: "2026-07-01", fromDaily: false, isRare: golden)
    }
    private func bed(_ m: [Collectible]) -> CollectibleSet {
        CollectibleSet(id: "b", templateID: "bed", displayName: "", capacity: 5, members: m)
    }

    // MARK: Progress

    @Test func speciesMatchTheIDsInSaveFiles() {
        let old = GardenPackage.shared.areas.flatMap(\.allSpecies)
        #expect(Set(old) == Set(HillSpecies.allCases.map(\.assetBase)))
        #expect(HillSpecies(assetBase: "pond_plant_iris") == .iris)
    }

    @Test func winningGrowsOnlyThatPatchAndStopsWhenFull() {
        var h = HillProgress()
        #expect(h.residents == [.marigold])
        #expect(h.win(for: .marigold).newBlooms == HillProgress.bloomsPerWin)
        for _ in 0..<20 { _ = h.win(for: .marigold) }
        #expect(h.patch(.marigold).blooms == HillProgress.fullPatch)
        #expect(h.win(for: .marigold).newBlooms == 0)
        // Filling a patch attracted exactly one newcomer, who hasn't grown.
        #expect(h.residents == [.marigold, .tulip])
        #expect(h.patch(.tulip).blooms == 0)
    }

    @Test func dailyAloneFillsTheWholeHill() {
        var h = HillProgress(), days = 0, order: [HillArea] = []
        while HillSpecies.allCases.contains(where: { !h.patch($0).isFull }) {
            if let a = h.win(for: h.dailySpecies).opened { order.append(a) }
            days += 1
            #expect(days < 400)
            if days >= 400 { return }
        }
        #expect(order == [.orchard, .pond, .meadow])
        #expect(h.residents.count == HillSpecies.allCases.count)
        #expect(days < 150)
    }

    /// The cards promise things ("Three more wins and..."), so every promise has to come true on time.
    @Test func whatTheCardsPromiseHappensExactlyThen() {
        var rng = SystemRandomNumberGenerator(), seen = Set<String>()
        for _ in 0..<60 {
            var h = HillProgress()
            for _ in 0..<170 {
                let s = h.residents.randomElement(using: &rng)!
                switch h.next(for: s) {
                case .newcomer(let wins):
                    seen.insert("newcomer")
                    let after = play(h, for: s, times: wins)
                    #expect(after.outcomes.dropLast().allSatisfy { $0.alsoArrived == nil && !$0.filled })
                    #expect(after.outcomes.last?.alsoArrived != nil)
                case .opens(let area, let wins):
                    seen.insert("opens")
                    let after = play(h, for: s, times: wins)
                    #expect(after.outcomes.dropLast().allSatisfy { $0.opened == nil })
                    #expect(after.outcomes.last?.opened == area)
                case .fullBloom(let wins):
                    seen.insert("fullBloom")
                    let after = play(h, for: s, times: wins)
                    #expect(after.outcomes.dropLast().allSatisfy { !$0.filled } && after.outcomes.last?.filled == true)
                case .help(let other):
                    seen.insert("help")
                    #expect(h.patch(s).isFull && h.isHere(other) && !h.patch(other).isFull)
                case .golden, .allGolden:
                    seen.insert("golden")
                    #expect(h.residents.allSatisfy { h.patch($0).isFull })
                }
                _ = h.win(for: Bool.random(using: &rng) ? h.dailySpecies : s)
            }
        }
        #expect(seen == ["newcomer", "opens", "fullBloom", "help", "golden"])
    }

    private func play(_ hill: HillProgress, for s: HillSpecies, times: Int) -> (hill: HillProgress, outcomes: [HillProgress.Outcome]) {
        var h = hill
        let outcomes = (0..<times).map { _ in h.win(for: s) }
        return (h, outcomes)
    }

    @Test func personalBestTurnsOneBloomGolden() {
        var h = HillProgress()
        #expect(h.win(for: .marigold, personalBest: true).turnedGolden)
        #expect(h.patch(.marigold).golden == 1)
        #expect(!h.win(for: .marigold).turnedGolden)
        #expect(h.patch(.marigold).golden == 1)
    }

    @Test func existingGardensMoveInWithoutLosingAnything() {
        let beds = [bed([plant("flowerbeds_plant_rose"), plant("flowerbeds_plant_rose", golden: true),
                         plant("flowerbeds_plant_tulip"), plant("orchard_plant_pear", golden: true)])]
        let h = HillProgress(moving: beds, areasUnlocked: 3)
        #expect(h.patch(.rose) == .init(blooms: 3, golden: 1))
        #expect(h.patch(.tulip) == .init(blooms: 1, golden: 0))
        #expect(h.patch(.pear) == .init(blooms: 1, golden: 1))
        // The pond was open but empty, so someone is there to meet you.
        #expect(h.areasOpen == 3 && h.isHere(.waterlily))
        #expect(h.newcomer == .marigold)
        #expect(HillProgress(moving: [], areasUnlocked: 1) == HillProgress())
    }

    @Test func progressSurvivesSaving() throws {
        var h = HillProgress()
        for _ in 0..<30 { _ = h.win(for: h.dailySpecies, personalBest: true) }
        #expect(try JSONDecoder().decode(HillProgress.self, from: JSONEncoder().encode(h)) == h)
    }

    // MARK: Feelings

    private var full: HillGarden { let g = HillGarden(.finished); g.clock = .day; return g }

    @Test func rivalsNoticeAWin() {
        let g = full
        g.celebrate(.tulip, now: now)
        #expect(g.mood(of: .tulip, date: now.addingTimeInterval(1)) == .delighted)
        #expect(g.mood(of: .marigold, date: now.addingTimeInterval(2)) == .lookRight)
        #expect(g.mood(of: .marigold, date: now.addingTimeInterval(4)) == .sulking)
    }

    @Test func absenceNeverShrinksAnythingAndEndsHappy() {
        let g = full, before = g.shown
        g.setAway(true, now: now)
        #expect(HillSpecies.allCases.allSatisfy { g.mood(of: $0, date: now) == .asleep })
        g.setAway(false, now: now)
        #expect(g.mood(of: .marigold, date: now.addingTimeInterval(2.4)) == .sulking)
        #expect(HillSpecies.allCases.allSatisfy { g.mood(of: $0, date: now.addingTimeInterval(4.8)) == .delighted })
        #expect(g.shown == before)
    }

    @Test func nightSleepsAndTapsPeek() {
        let g = full; g.clock = .night
        #expect(g.mood(of: .daisy, date: now) == .asleep)
        g.greet(.daisy, now: now)
        #expect(g.mood(of: .daisy, date: now.addingTimeInterval(1)) == .content)
    }

    @Test func theFlowerYouWonForStaysPleased() {
        var h = HillProgress()
        for _ in 0..<3 { _ = h.win(for: .tulip) }
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: now)!
        let g = HillGarden(h)
        g.clock = .day
        g.celebrate(.marigold, now: noon)
        for s in 1..<60 { #expect([.delighted, .content].contains(g.mood(of: .marigold, date: noon.addingTimeInterval(Double(s))))) }
        #expect((60..<240).contains { g.mood(of: .marigold, date: noon.addingTimeInterval(Double($0))) == .lookRight })
    }
}
