import SwiftUI

struct StatsView: View {
    var playerData: PlayerData

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    @ScaledMetric(relativeTo: .largeTitle) private var runSize = 50

    private var stats: PlayerStats { playerData.stats }
    /// Whoever has had the most of your attention has opinions about how it's going.
    private var companion: HillSpecies {
        let hill = playerData.hill
        return hill.residents.max { (hill.patch($0).blooms, -$0.number) < (hill.patch($1).blooms, -$1.number) } ?? .marigold
    }
    private var run: DailyRun { DailyRun(stats: stats, history: playerData.dailyHistory) }

    var body: some View {
        ZStack {
            PaperWall()
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 0) { masthead; runCard }
                    tallyCard
                    bestTimesCard
                    DailyCalendarView(dailyHistory: playerData.dailyHistory)
                }
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            // Cards slip away below the clock instead of running through it.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 12)
                    Color.black
                }
                .ignoresSafeArea(edges: [.bottom, .horizontal])
            }
        }
    }

    // MARK: The daily run

    /// The title, with someone standing on the card below it.
    private var masthead: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        return layout {
            PaperTitle("How it's growing")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.bottom, typeSize.isAccessibilitySize ? 0 : 34)
            TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
                HillCharacter(species: companion, mood: run.mood, t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
            }
            .frame(width: 300, height: 400, alignment: .bottom)
            .shadow(color: Paper.shade.opacity(0.28), radius: 6, x: 8, y: 6)
            .scaleEffect(0.52, anchor: .bottom)
            .frame(width: 140, height: 200, alignment: .bottom)
            .accessibilityHidden(true)
        }
    }

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) { runHeadline }
                VStack(alignment: .leading, spacing: 0) { runHeadline }
            }
            .accessibilityElement(children: .combine)
            Text(run.remark(from: companion.name))
                .font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if stats.longestStreak > 0 {
                PaperTag(text: "Longest streak: \(DailyRun.days(stats.longestStreak))", systemImage: "trophy.fill")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(seed: 31, lift: 1.4)
    }

    @ViewBuilder
    private var runHeadline: some View {
        switch run {
        case .going(let days, _, _):
            Text("\(days)").font(.system(size: runSize, weight: .black, design: .rounded))
                .foregroundStyle(Paper.leafDeep)
            Text(days == 1 ? "day so far" : "days in a row").font(Paper.title(.title2)).foregroundStyle(Paper.ink)
        case .new:
            Text("A fresh start").font(Paper.title(.title2)).foregroundStyle(Paper.ink)
        case .resting:
            Text("Ready when you are").font(Paper.title(.title2)).foregroundStyle(Paper.ink)
        }
    }

    // MARK: Tallies

    private var tallyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 22) {
                    total
                    VStack(alignment: .leading, spacing: 10) { extras }
                }
                VStack(alignment: .leading, spacing: 14) { total; extras }
            }
            if stats.totalSolved == 0 {
                Text("Everyone starts with a clean sheet.").font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(seed: 32)
    }

    private var total: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(stats.totalSolved)").font(Paper.title(.largeTitle)).foregroundStyle(Paper.ink)
            Text(stats.totalSolved == 1 ? "puzzle solved" : "puzzles solved").font(Paper.label(.subheadline)).foregroundStyle(Paper.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var extras: some View {
        extra(stats.flawlessSolves, "without a wrong guess", icon: "checkmark.seal.fill")
        extra(stats.thornsSolves, "in Thorns mode", icon: "exclamationmark.triangle.fill")
    }

    private func extra(_ n: Int, _ label: String, icon: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).font(.system(.footnote)).foregroundStyle(Paper.leaf).accessibilityHidden(true)
            Text("\(n)").font(Paper.label()).foregroundStyle(Paper.ink)
            Text(label).font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // or "without" splits on a small phone
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Best times

    private var bestTimesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Best times").font(Paper.title(.title3)).foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
            ForEach(GridSize.allCases, id: \.self) { bestTime($0) }
            Text("Quick best times earn bronze, silver and gold.")
                .font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(seed: 33)
    }

    private func bestTime(_ size: GridSize) -> some View {
        let time = stats.bestTimes[size].map(SolveTime.init)
        let medal = stats.bestTimes[size].flatMap { TimeMedal.medal(for: $0, size: size) }
        return HStack(spacing: 12) {
            PaperRosette(medal: medal)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { sizeAndMedal(size, medal); Spacer(minLength: 8); timeText(time) }
                VStack(alignment: .leading, spacing: 2) { sizeAndMedal(size, medal); timeText(time) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([size.label, time?.spoken ?? "no time yet", medal.map { "\($0.displayName) medal" }].compactMap(\.self).joined(separator: ", "))
    }

    private func sizeAndMedal(_ size: GridSize, _ medal: TimeMedal?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(size.label).font(Paper.label()).foregroundStyle(Paper.ink)
            if let medal { Text(medal.displayName).font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft) }
        }
    }

    @ViewBuilder
    private func timeText(_ time: SolveTime?) -> some View {
        if let time {
            Text(time.text).font(Paper.title(.title3)).monospacedDigit().foregroundStyle(Paper.ink)
        } else {
            Text("No time yet").font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
        }
    }
}

// MARK: - How the daily is going

/// The saved streak only changes when a daily is solved, so it can describe a run that has
/// already ended. This reads the history to tell, and never makes a fuss about it.
enum DailyRun: Equatable {
    case new
    case going(days: Int, solvedToday: Bool, longest: Int)
    case resting(everStarted: Bool)

    init(stats: PlayerStats, history: [String: DailyResult], now: Date = .now) {
        let key = PlayerData.dateFormatter()
        let today = history[key.string(from: now)] != nil
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now).map { history[key.string(from: $0)] != nil } ?? false
        if stats.totalSolved == 0 { self = .new }
        else if today || yesterday, stats.currentStreak > 0 {
            self = .going(days: stats.currentStreak, solvedToday: today, longest: stats.longestStreak)
        }
        else { self = .resting(everStarted: stats.longestStreak > 0) }
    }

    var mood: HillMood {
        switch self {
        case .new, .going(_, true, _): return .delighted
        case .going, .resting: return .content
        }
    }

    func remark(from name: String) -> String {
        switch self {
        case .new:
            return "\(name) has saved you a spot. Solve a puzzle and this page starts to fill in."
        case .going(let days, true, let longest):
            return days > 1 && days >= longest ? "Your longest yet. \(name) is telling everyone." : "Today's puzzle is done. \(name) approves."
        case .going(let days, false, let longest):
            return "Today's puzzle makes it \(days + 1)" + (days + 1 > longest ? ", your longest yet." : ". \(name) isn't hinting.")
        case .resting(true):
            return "\(name) is still here, and so is everything you grew. Today's puzzle starts a new streak."
        case .resting(false):
            return "Today's puzzle starts a streak, if you fancy one. \(name) is easy either way."
        }
    }

    static func days(_ n: Int) -> String { n == 1 ? "1 day" : "\(n) days" }
}

#Preview {
    StatsView(playerData: PlayerData.shared)
}
