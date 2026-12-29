import SwiftUI

struct ContentView: View {
    var playerData: PlayerData
    var storeManager: StoreManager

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showLaunch = true
    @Bindable private var navigation = AppNavigation.shared

    @Bindable private var launcher = GameLauncher.shared

    var body: some View {
        ZStack {
            TabView(selection: $navigation.selectedTab) {
                HomeView(playerData: playerData, storeManager: storeManager)
                    .tabItem {
                        Label("Home", systemImage: "leaf.fill")
                    }
                    .tag(AppNavigation.Tab.home.rawValue)

                HillsideView(playerData: playerData)
                    .tabItem {
                        Label("Garden", systemImage: "tree.fill")
                    }
                    .tag(AppNavigation.Tab.garden.rawValue)

                StatsView(playerData: playerData)
                    .tabItem {
                        Label("Stats", systemImage: "chart.bar.fill")
                    }
                    .tag(AppNavigation.Tab.stats.rawValue)

                NavigationStack {
                    SettingsView()
                }
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppNavigation.Tab.settings.rawValue)
            }
            .tint(Paper.leafDeep)

            if showLaunch {
                LaunchScreenView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.easeOut(duration: 0.4)) {
                    showLaunch = false
                }
            }
        }
        .fullScreenCover(item: $launcher.current) { game in
            GameView(game: game, isDaily: GameSession.shared.isDaily, playerData: playerData)
        }
        .sheet(isPresented: $launcher.showPaywall) { PaywallView() }
        .fullScreenCover(isPresented: Binding(
            get: { !hasSeenOnboarding },
            set: { _ in }
        )) {
            OnboardingView {
                hasSeenOnboarding = true
            }
        }
    }
}

#Preview {
    ContentView(playerData: PlayerData.shared, storeManager: StoreManager.shared)
}
