import SwiftUI

struct ContentView: View {
    var playerData: PlayerData
    var storeManager: StoreManager

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showLaunch = true
    @Environment(\.scenePhase) private var scenePhase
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
            GameView(game: game, playerData: playerData)
        }
        .sheet(isPresented: $launcher.showPaywall) { PaywallView() }
        .alert("That board didn't work out", isPresented: Binding(get: { launcher.failed != nil }, set: { if !$0 { launcher.failed = nil } }),
               presenting: launcher.failed) { request in
            Button("Try again") { launcher.tryAgain(request) }
            Button("Not now", role: .cancel) {}
        } message: { _ in
            Text("We couldn't make a puzzle this time. It's rare, and trying again usually does it.")
        }
        // Waits for the puzzle to be put away, so it never interrupts a win.
        .alert(playerData.saveProblem?.title ?? "", isPresented: Binding(
            get: { playerData.saveProblem != nil && launcher.current == nil && hasSeenOnboarding && !showLaunch },
            set: { if !$0 { playerData.saveProblem = nil } }
        ), presenting: playerData.saveProblem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0.message) }
        .onChange(of: scenePhase) { _, phase in if phase == .active { playerData.wake() } }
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
