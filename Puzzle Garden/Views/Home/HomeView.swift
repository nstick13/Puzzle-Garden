import SwiftUI

/// Your flowers on the shelf, and under it everything you can play.
struct HomeView: View {
    var playerData: PlayerData
    var storeManager: StoreManager

    @State private var garden: HillGarden
    @State private var cast: [HillSpecies]
    @Environment(\.scenePhase) private var scenePhase

    /// In-progress game holder — backing out of a puzzle never discards it.
    private var session: GameSession { .shared }

    init(playerData: PlayerData, storeManager: StoreManager) {
        self.playerData = playerData
        self.storeManager = storeManager
        _garden = State(initialValue: HillGarden(playerData.hill))
        _cast = State(initialValue: HomeCast.today(on: playerData.hill))
    }

    var body: some View {
        // Ticks over so night falls, and a new day's puzzle arrives, while Home is open.
        TimelineView(.everyMinute) { ctx in
            let night = garden.isNight(at: ctx.date)
            GeometryReader { g in
                ScrollView {
                    VStack(spacing: 22) {
                        HomeSet(garden: garden, cast: cast, night: night, screen: g.fullSize, topInset: g.safeAreaInsets.top)
                        cards
                            .padding(.horizontal, 22)
                            .frame(maxWidth: 520)
                    }
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background { HomeWall(night: night) }
            // Whoever today's puzzle was for takes the middle of the shelf. (Goes back to
            // unsolved at midnight, which brings out the new day's cast.)
            .onChange(of: playerData.isDailySolved()) { _, solved in
                cast = HomeCast.today(on: playerData.hill, featuring: solved ? playerData.lastOutcome?.species : nil)
            }
        }
        .onChange(of: playerData.hill) { _, hill in
            garden.show(hill)
            cast = HomeCast.today(on: hill)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cast = HomeCast.today(on: playerData.hill) }
        }
    }

    // MARK: Cards

    /// Only one button is ever the loud one: the daily, then whatever is left to do.
    private var cards: some View {
        let solved = playerData.isDailySolved()
        let daily = session.pausedDaily, free = session.pausedFree
        return VStack(spacing: 16) {
            // A half-done daily is resumed, not offered twice.
            if let daily { HomeResumeCard(game: daily, isDaily: true, loud: true) }
            else { HomeDailyCard(playerData: playerData, solved: solved) }
            if let free { HomeResumeCard(game: free, isDaily: false, loud: solved && daily == nil) }
            HomeFreePlayCard(species: playerData.hill.neediest, store: storeManager, loud: solved && daily == nil && free == nil)
        }
    }
}

extension GeometryProxy {
    /// Including the safe areas.
    var fullSize: CGSize {
        CGSize(width: size.width + safeAreaInsets.leading + safeAreaInsets.trailing,
               height: size.height + safeAreaInsets.top + safeAreaInsets.bottom)
    }
}

#Preview {
    HomeView(playerData: PlayerData.shared, storeManager: StoreManager.shared)
}
