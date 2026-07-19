import SwiftUI

struct StatsView: View {
    var playerData: PlayerData

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.97, green: 0.95, blue: 0.90)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        streakCards
                        totalCard
                        masteryCards
                        bestTimesCard
                        DailyCalendarView(dailyHistory: playerData.dailyHistory)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Stats")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var streakCards: some View {
        HStack(spacing: 12) {
            statCard(
                title: "Current Streak",
                value: "\(playerData.stats.currentStreak)",
                icon: "flame.fill",
                color: Color(red: 0.90, green: 0.55, blue: 0.25)
            )
            statCard(
                title: "Longest Streak",
                value: "\(playerData.stats.longestStreak)",
                icon: "trophy.fill",
                color: Color(red: 0.72, green: 0.55, blue: 0.35)
            )
        }
    }

    private var totalCard: some View {
        statCard(
            title: "Total Solved",
            value: "\(playerData.stats.totalSolved)",
            icon: "leaf.fill",
            color: Color(red: 0.25, green: 0.50, blue: 0.28)
        )
    }

    // Mastery track: recognition for heavy play that never inflates the garden.
    private var masteryCards: some View {
        HStack(spacing: 12) {
            statCard(
                title: "Flawless Solves",
                value: "\(playerData.stats.flawlessSolves)",
                icon: "checkmark.seal.fill",
                color: Color(red: 0.25, green: 0.50, blue: 0.28)
            )
            statCard(
                title: "Thorns Solves",
                value: "\(playerData.stats.thornsSolves)",
                icon: "exclamationmark.triangle.fill",
                color: Color(red: 0.60, green: 0.30, blue: 0.25)
            )
        }
    }

    private var bestTimesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Best Times", systemImage: "clock.fill")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))

            ForEach(GridSize.allCases, id: \.self) { size in
                HStack {
                    Text(size.label)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                    Spacer()
                    if let best = playerData.stats.bestTimes[size] {
                        if let medal = TimeMedal.medal(for: best, size: size) {
                            Image(systemName: "medal.fill")
                                .font(.system(.subheadline))
                                .foregroundStyle(medalColor(medal))
                                .accessibilityLabel("\(medal.displayName) medal")
                        }
                        Text(formatTime(best))
                            .font(.system(.body, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                    } else {
                        Text("--:--")
                            .font(.system(.body, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color(red: 0.70, green: 0.65, blue: 0.58))
                    }
                }
            }

            Text("Medals for fast best times — bronze, silver, gold at each size.")
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(Color(red: 0.60, green: 0.52, blue: 0.42))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.94, green: 0.91, blue: 0.86))
        )
    }

    private func medalColor(_ medal: TimeMedal) -> Color {
        switch medal {
        case .gold:   return Color(red: 0.85, green: 0.65, blue: 0.13)
        case .silver: return Color(red: 0.62, green: 0.64, blue: 0.68)
        case .bronze: return Color(red: 0.72, green: 0.48, blue: 0.28)
        }
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(.title2))
                .foregroundStyle(color)
            Text(value)
                .font(.system(.largeTitle, design: .rounded).bold())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(Color(red: 0.20, green: 0.15, blue: 0.10))
            Text(title)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.94, green: 0.91, blue: 0.86))
        )
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }
}

#Preview {
    StatsView(playerData: PlayerData.shared)
}
