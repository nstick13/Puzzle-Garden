import SwiftUI

struct ContentView: View {
    var playerData: PlayerData
    var storeManager: StoreManager

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showLaunch = true
    @Bindable private var navigation = AppNavigation.shared

    #if DEBUG
    /// v3 prototype switch (Settings → Prototype). Release builds always show the real garden.
    @AppStorage("showHillsidePrototype") private var showHillside = true
    #endif

    @ViewBuilder
    private var gardenTab: some View {
        #if DEBUG
        if showHillside { HillsideView() } else { GardenView(playerData: playerData) }
        #else
        GardenView(playerData: playerData)
        #endif
    }

    var body: some View {
        ZStack {
            TabView(selection: $navigation.selectedTab) {
                HomeView(playerData: playerData, storeManager: storeManager)
                    .tabItem {
                        Label("Home", systemImage: "leaf.fill")
                    }
                    .tag(AppNavigation.Tab.home.rawValue)

                gardenTab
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
            .tint(Color(red: 0.25, green: 0.50, blue: 0.28))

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
