import SwiftUI

/// Home's own wall, title and shelf, with the flowers popping up onto it. `ContentView` fades
/// this away to the real Home, which has everyone standing in the same places.
struct LaunchScreenView: View {
    @State private var garden = HillGarden(PlayerData.shared.hill)
    @State private var cast = HomeCast.today(on: PlayerData.shared.hill)
    @State private var standing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let night = garden.isNight(at: .now)
        GeometryReader { g in
            HomeSet(garden: garden, cast: cast, night: night, screen: g.fullSize, topInset: g.safeAreaInsets.top,
                    standing: standing || reduceMotion)
        }
        .background { HomeWall(night: night) }
        .onAppear { standing = true }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puzzle Garden")
    }
}

#Preview {
    LaunchScreenView()
}
