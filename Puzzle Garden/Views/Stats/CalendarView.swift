import SwiftUI

/// A paper wall calendar of the dailies: every day you solved one has a flower stuck on it.
/// The history doesn't say which flower was played for, so they are all the same plain cut-out.
struct DailyCalendarView: View {
    let dailyHistory: [String: DailyResult]

    @State private var month = Date()
    @State private var selected: Date?

    /// The reader's own calendar, including the day their week starts on.
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        VStack(spacing: 0) {
            monthHeader
            VStack(spacing: 10) {
                weekdayHeader
                daysGrid
                if let selected, let result = result(on: selected) { solveDetail(selected, result) }
            }
            .padding(.horizontal, 10).padding(.vertical, 14)
        }
        .paperCard(seed: 34)
        .overlay(alignment: .top) { pins }
        .padding(.top, 8)
    }

    /// Two paper discs holding it to the wall.
    private var pins: some View {
        HStack {
            ForEach(0..<2, id: \.self) { i in
                if i == 1 { Spacer() }
                CutPiece(shape: Circle(), color: Paper.marigold).frame(width: 18, height: 18)
            }
        }
        .padding(.horizontal, 74)
        .offset(y: -8)
        .accessibilityHidden(true)
    }

    // MARK: Month

    private var monthHeader: some View {
        HStack(spacing: 4) {
            pageButton("chevron.backward", label: "Previous month", by: -1)
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(Paper.title(.title3)).foregroundStyle(Paper.cream)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            pageButton("chevron.forward", label: "Next month", by: 1)
                .disabled(isThisMonth)
                .opacity(isThisMonth ? 0.35 : 1)
        }
        .padding(.horizontal, 8).padding(.vertical, 8)
        .paperCard(Paper.leafDeep, seed: 35, lift: 0.4)
    }

    private func pageButton(_ icon: String, label: String, by delta: Int) -> some View {
        Button {
            guard let next = calendar.date(byAdding: .month, value: delta, to: month) else { return }
            month = next
            selected = nil
        } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .heavy)).foregroundStyle(Paper.cream)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private var isThisMonth: Bool { calendar.compare(month, to: .now, toGranularity: .month) != .orderedAscending }

    private var weekdayHeader: some View {
        let names = calendar.veryShortStandaloneWeekdaySymbols
        return LazyVGrid(columns: columns, spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(names[(i + calendar.firstWeekday - 1) % 7])
                    .font(Paper.label(.footnote)).foregroundStyle(Paper.inkSoft)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
        }
        // Each day below says its own weekday.
        .accessibilityHidden(true)
    }

    // MARK: Days

    private var daysGrid: some View {
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                if let day { dayCell(day) } else { Color.clear.frame(height: 44).accessibilityHidden(true) }
            }
        }
    }

    /// The month's days, after enough blanks to put the first under its weekday.
    private var cells: [Date?] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let blanks = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: blanks) + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    @ViewBuilder
    private func dayCell(_ day: Date) -> some View {
        if let result = result(on: day) {
            let isOpen = selected == day
            Button { selected = isOpen ? nil : day } label: {
                dayNumber(day, solved: true)
                    .background { CutPiece(shape: Scallop(petals: 6, depth: 0.24), color: isOpen ? Paper.gold : Paper.marigold, lift: isOpen ? 1.6 : 0.8)
                        .frame(width: 39, height: 39).rotationEffect(.degrees(Double(calendar.component(.day, from: day) * 7 % 5 - 2) * 6)) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spokenDay(day) + ", solved")
            .accessibilityValue(isOpen ? "\(result.gridSize.label) in \(SolveTime(result.solveTime).spoken)" : "")
            .accessibilityHint("Shows the size and time")
            .accessibilityAddTraits(isOpen ? .isSelected : [])
        } else {
            dayNumber(day, solved: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenDay(day))
        }
    }

    private func dayNumber(_ day: Date, solved: Bool) -> some View {
        let isToday = calendar.isDateInToday(day)
        return Text(day.formatted(.dateTime.day()))
            .font(solved || isToday ? Paper.title(.subheadline) : Paper.text(.subheadline))
            .foregroundStyle(solved || isToday ? Paper.ink : Paper.inkSoft)
            .opacity(day > .now ? 0.5 : 1)
            // Seven columns leave no room to grow past this; the detail card below does.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: 24)
            .frame(maxWidth: .infinity).frame(height: 44)
            .overlay {
                if isToday { Circle().strokeBorder(Paper.leafDeep, lineWidth: 2.5).frame(width: 44, height: 44) }
            }
            .contentShape(Rectangle())
    }

    private func solveDetail(_ day: Date, _ result: DailyResult) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(Paper.label(.subheadline)).foregroundStyle(Paper.ink)
            Text("\(result.gridSize.label) solved in \(SolveTime(result.solveTime).text)").font(Paper.text(.subheadline)).foregroundStyle(Paper.inkSoft)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(Paper.creamDeep, corner: 12, seed: 36, lift: 0.4)
        .padding(.horizontal, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spokenDay(day)). \(result.gridSize.label) solved in \(SolveTime(result.solveTime).spoken)")
    }

    // MARK: Helpers

    private func result(on day: Date) -> DailyResult? { dailyHistory[PlayerData.dateFormatter().string(from: day)] }

    private func spokenDay(_ day: Date) -> String {
        let name = day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        return calendar.isDateInToday(day) ? "Today, \(name)" : name
    }
}

#Preview {
    ZStack {
        PaperWall()
        DailyCalendarView(dailyHistory: [PlayerData.todayString(): DailyResult(date: PlayerData.todayString(), gridSize: .five, solveTime: 95, completed: true)])
            .padding()
    }
}
