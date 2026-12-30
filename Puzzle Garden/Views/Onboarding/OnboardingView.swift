import SwiftUI

/// The story, told once: they can't stand each other, so keep them apart, and here is your hill.
struct OnboardingView: View {
    var onDismiss: () -> Void

    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.dynamicTypeSize) private var typeSize

    private let pageCount = 4
    private var isLast: Bool { page == pageCount - 1 }

    var body: some View {
        GeometryReader { g in
            // An iPad has room for both the pictures and the largest words.
            let isTight = typeSize.isAccessibilitySize && g.size.height < 1000
            pages.environment(\.isShortScreen, g.size.height < 700 || isTight)
                .environment(\.isWordy, isTight && (typeSize >= .accessibility2 || g.size.height < 700))
                .environment(\.isSmallPhone, g.size.height < 700)
        }
        .background { PaperWall() }
    }

    private var pages: some View {
        VStack(spacing: 0) {
            skip
            TabView(selection: $page) {
                FeudPage().tag(0)
                DeductionPage(isShowing: page == 1).tag(1)
                ControlsPage(isShowing: page == 2).tag(2)
                HillPage(isShowing: page == 3).tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            footer
        }
    }

    private var skip: some View {
        HStack {
            Spacer()
            Button("Skip", action: onDismiss)
                .font(Paper.label(.subheadline))
                .dynamicTypeSize(...Paper.largestLettering)
                .foregroundStyle(Paper.ink)
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                // "Get started" does the same job on the last page.
                .opacity(isLast ? 0 : 1)
                .disabled(isLast)
                .accessibilityHidden(isLast)
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                ForEach(0..<pageCount, id: \.self) { i in
                    Circle()
                        .fill(i == page ? Paper.leafDeep : Paper.cream)
                        .overlay(Circle().stroke(Paper.shade.opacity(0.25), lineWidth: 1))
                        .frame(width: 11, height: 11)
                        .shadow(color: Paper.shade.opacity(0.3), radius: 0.8, x: 0.8, y: 1.2)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Page \(page + 1) of \(pageCount)")
            .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }

            Button(isLast ? "Get started" : "Next") {
                if isLast { onDismiss() } else { turn(1) }
            }
            .buttonStyle(.paper())
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .frame(maxWidth: 520)
    }

    private func turn(_ step: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
            page = min(max(page + step, 0), pageCount - 1)
        }
    }
}

// MARK: - Page layout

extension EnvironmentValues {
    /// A phone like the SE, where the pictures shrink so that the words fit under them.
    @Entry fileprivate var isShortScreen = false
    /// Text so large that the pictures keep only what the words can't say.
    @Entry fileprivate var isWordy = false
    @Entry fileprivate var isSmallPhone = false
}

/// A heading, a picture and some words. Scrolls when large text makes it taller than the screen.
private struct StoryPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isShortScreen) private var isShort

    var body: some View {
        ScrollView {
            VStack(spacing: isShort ? 12 : 16) {
                // The set line breaks only suit ordinary text sizes.
                PaperTitle(typeSize.isAccessibilitySize ? title.replacing("\n", with: " ") : title, style: isShort ? .title2 : .title)
                    .fixedSize(horizontal: false, vertical: true)
                content
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)
            .padding(.bottom, isShort ? 8 : 16)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

private struct RuleRow: View {
    let icon: String
    let text: LocalizedStringKey
    @ScaledMetric private var iconWidth: CGFloat = 26

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon)
                .font(Paper.label(.body))
                .foregroundStyle(Paper.leafDeep)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            Text(text)
                .font(Paper.text())
                .foregroundStyle(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

private struct RuleCard<Rows: View>: View {
    var seed = 1
    @ViewBuilder let rows: Rows
    var body: some View {
        VStack(alignment: .leading, spacing: 11) { rows }
            .padding(16)
            .paperCard(seed: seed)
    }
}

/// A character standing on something, at a fraction of its size on the hill.
private struct StoryActor: View {
    let species: HillSpecies
    var mood: HillMood = .content
    var scale: CGFloat = 0.34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            HillCharacter(species: species, mood: mood, t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
        }
        .shadow(color: Paper.shade.opacity(0.28), radius: 6, x: 8, y: 6)
        .frame(width: 240, height: 400, alignment: .bottom)
        .scaleEffect(scale, anchor: .bottom)
        .frame(width: 240 * scale, height: 400 * scale, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

// MARK: - Page 1: the feud

private struct FeudPage: View {
    @Environment(\.isShortScreen) private var isShort
    @Environment(\.isWordy) private var isWordy
    private var scale: CGFloat { isShort ? 0.25 : 0.34 }
    var body: some View {
        StoryPage(title: "These flowers can't\nstand each other") {
            // With very large text they stand on the rules instead of the board.
            VStack(spacing: -5) {
                HStack(alignment: .bottom, spacing: 0) {
                    StoryActor(species: .marigold, mood: .lookRight, scale: scale)
                    StoryActor(species: .tulip, mood: .lookLeft, scale: scale)
                    StoryActor(species: .daisy, mood: .delighted, scale: scale)
                }
                .zIndex(1)
                if isWordy { rules } else {
                    LessonBoard(flowers: Set(Lesson.solution), wrong: Lesson.tooClose)
                        .frame(maxWidth: isShort ? 160 : 208)
                        .accessibilityElement()
                        .accessibilityLabel("A finished board. Four flowers, each with its own row, column and color. A fifth square is crossed out in red because it touches two of them.")
                }
            }
            if !isWordy { rules }
        }
    }

    private var rules: some View {
        RuleCard {
            RuleRow(icon: "square.grid.2x2.fill", text: "So give each one its **own color**")
            RuleRow(icon: "arrow.left.and.right", text: "Its **own row** and its **own column**")
            RuleRow(icon: "arrow.up.left.and.arrow.down.right", text: "And **no two touching**, not even diagonally")
        }
    }
}

// MARK: - Page 2: how to think

/// Teaches elimination rather than guessing. The board solves itself: one flower rules out its
/// row, column and neighbors, which forces the next, and so on.
private struct DeductionPage: View {
    let isShowing: Bool

    @Environment(\.isShortScreen) private var isShort
    @Environment(\.isWordy) private var isWordy
    @Environment(\.isSmallPhone) private var isSmallPhone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flowers: Set<Lesson.Cell> = []
    @State private var ruledOut: Set<Lesson.Cell> = []
    @State private var forced: Lesson.Cell?
    @State private var planted: Lesson.Cell?
    @State private var caption = Self.opening

    private static let opening = "One flower for every row, column and color."

    var body: some View {
        StoryPage(title: "You never\nhave to guess") {
            VStack(spacing: -5) {
                if !isWordy {
                    StoryActor(species: .cornflower, mood: flowers.count == 4 ? .delighted : .content, scale: isShort ? 0.25 : 0.34)
                        .zIndex(1)
                }
                LessonBoard(flowers: flowers, marks: ruledOut, forced: forced, planted: planted)
                    .frame(maxWidth: isWordy ? (isSmallPhone ? 136 : 180) : isShort ? 220 : 290)
            }
            .accessibilityElement()
            .accessibilityLabel("A worked example. One flower rules out its row, its column and every square it would touch. That leaves a single square for the next flower, and so on until the board is solved.")
            // The longest caption sets the height, so the board never jumps.
            Text("Nobody else can share its row or column, or touch it.")
                .hidden()
                .overlay { Text(caption) }
                .font(Paper.label(.body))
                .dynamicTypeSize(...(isSmallPhone ? DynamicTypeSize.accessibility1 : .accessibility3))   // it has to be read alongside the board
                .foregroundStyle(Paper.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .paperCard(seed: 4)
                .accessibilityHidden(true)
        }
        .task(id: isShowing) {
            guard isShowing else { return }
            if reduceMotion { showSolved() } else { await play() }
        }
    }

    private func showSolved() {
        flowers = Set(Lesson.solution)
        ruledOut = Set(Lesson.cells).subtracting(flowers)
        caption = "Every flower here was forced by logic."
    }

    private func play() async {
        do {
            while true {
                withAnimation(.easeInOut(duration: 0.3)) { flowers = []; ruledOut = []; forced = nil }
                planted = nil
                caption = Self.opening
                try await pause(1.4)

                caption = "Start with one flower."
                plant(Lesson.first)
                try await pause(1.2)

                caption = "Nobody else can share its row or column, or touch it."
                rule(Lesson.outAfterFirst)
                try await pause(2.2)

                try await force(Lesson.second, "Only one square left in this row.", then: Lesson.outAfterSecond)
                try await force(Lesson.third, "Only one left in this color, too.", then: Lesson.outAfterThird)
                try await force(Lesson.fourth, "And the last one falls into place.", then: [])

                caption = "Rule out the impossible. That's the whole trick."
                try await pause(3)
            }
        } catch {}   // Cancelled: the page was turned.
    }

    /// Point out a square that's the only one left, then plant it and rule out what follows.
    private func force(_ cell: Lesson.Cell, _ text: String, then out: [Lesson.Cell]) async throws {
        caption = text
        withAnimation(.easeInOut(duration: 0.25)) { forced = cell }
        try await pause(1.1)
        withAnimation(.easeInOut(duration: 0.2)) { forced = nil }
        plant(cell)
        rule(out)
        try await pause(1.3)
    }

    private func plant(_ cell: Lesson.Cell) { flowers.insert(cell); planted = cell }
    private func rule(_ cells: [Lesson.Cell]) { ruledOut.formUnion(cells) }
    private func pause(_ seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds)) }
}

// MARK: - Page 3: the controls

private struct ControlsPage: View {
    let isShowing: Bool

    @Environment(\.isShortScreen) private var isShort
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flowers: Set<Lesson.Cell> = []
    @State private var marks: Set<Lesson.Cell> = []
    @State private var planted: Lesson.Cell?
    /// Where the finger is, and whether it's pressing.
    @State private var finger = Lesson.Cell(row: 0, col: 0)
    @State private var pressing = false
    @State private var fingerShown = false

    private static let corner = Lesson.Cell(row: 0, col: 0)
    /// Dragging across these is a real move: all three touch the first flower.
    private static let dragged = (0...2).map { Lesson.Cell(row: 1, col: $0) }

    var body: some View {
        StoryPage(title: "Tap, double\u{2011}tap,\ndrag") {
            LessonBoard(rows: 0..<2, flowers: flowers, marks: marks, planted: planted) { size in
                fingertip(size)
            }
            .frame(maxWidth: isShort ? 240 : 330)
            .accessibilityHidden(true)
            .padding(.vertical, 8)
            RuleCard(seed: 5) {
                RuleRow(icon: "hand.point.up.left.fill", text: "**Tap** to rule a square out. Tap again to clear it")
                RuleRow(icon: "hand.tap.fill", text: "**Double-tap** to plant a flower. Only a quick double tap counts as a guess")
                RuleRow(icon: "hand.draw.fill", text: "**Drag** to rule out lots of squares in one go")
            }
        }
        .task(id: isShowing) {
            guard isShowing else { return }
            if reduceMotion {
                flowers = [Lesson.first]
                marks = Set([Self.corner] + Self.dragged)
            } else {
                await play()
            }
        }
    }

    private func fingertip(_ cell: CGFloat) -> some View {
        Circle()
            .fill(Paper.cream.opacity(pressing ? 0.85 : 0.5))
            .overlay(Circle().stroke(Paper.ink.opacity(0.55), lineWidth: 2))
            .frame(width: cell * 0.44, height: cell * 0.44)
            .shadow(color: Paper.shade.opacity(0.35), radius: pressing ? 1 : 4, x: pressing ? 1 : 4, y: pressing ? 1 : 6)
            .scaleEffect(pressing ? 0.8 : 1)
            // Low in the square, so it never hides what it just did.
            .position(x: (CGFloat(finger.col) + 0.76) * cell, y: (CGFloat(finger.row) + 0.8) * cell)
            .opacity(fingerShown ? 1 : 0)
    }

    private func play() async {
        do {
            while true {
                withAnimation(.easeInOut(duration: 0.3)) { flowers = []; marks = [] }
                planted = nil
                finger = Self.corner
                withAnimation(.easeIn(duration: 0.2)) { fingerShown = true }
                try await pause(0.8)

                // Tap, tap again to clear, and once more to leave it marked.
                for on in [true, false, true] {
                    try await press()
                    if on { marks.insert(Self.corner) } else { marks.remove(Self.corner) }
                    try await pause(0.8)
                }

                try await move(to: Lesson.first)
                try await press()
                try await press()
                flowers.insert(Lesson.first)
                planted = Lesson.first
                try await pause(1.3)

                try await move(to: Self.dragged[0])
                withAnimation(.easeOut(duration: 0.12)) { pressing = true }
                for cell in Self.dragged {
                    withAnimation(.linear(duration: 0.26)) { finger = cell }
                    try await pause(0.2)
                    marks.insert(cell)
                    try await pause(0.12)
                }
                withAnimation(.easeOut(duration: 0.12)) { pressing = false }
                withAnimation(.easeOut(duration: 0.4).delay(0.3)) { fingerShown = false }
                try await pause(2.4)
            }
        } catch {
            pressing = false
            fingerShown = false
        }
    }

    private func press() async throws {
        withAnimation(.easeOut(duration: 0.08)) { pressing = true }
        try await pause(0.11)
        withAnimation(.easeOut(duration: 0.08)) { pressing = false }
        try await pause(0.09)
    }

    private func move(to cell: Lesson.Cell) async throws {
        withAnimation(.easeInOut(duration: 0.4)) { finger = cell }
        try await pause(0.6)
    }

    private func pause(_ seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds)) }
}

// MARK: - Page 4: your hill

private struct HillPage: View {
    let isShowing: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isShortScreen) private var isShort
    @State private var blooms = 0
    @State private var happy = false

    var body: some View {
        StoryPage(title: "And this is\nyour hill") {
            scene
            RuleCard(seed: 8) {
                RuleRow(icon: "person.fill", text: "**One flower lives here now.** Marigold was here first, and will mention it")
                RuleRow(icon: "leaf.fill", text: "**Win a puzzle for a flower** and its patch grows")
                RuleRow(icon: "figure.walk.arrival", text: "**More move in** as you go. They'll cope")
            }
        }
        .task(id: isShowing) {
            blooms = 0
            guard isShowing else { return }
            await grow()
        }
    }

    /// The lowest slope of the real hill, with Marigold on it.
    private var scene: some View {
        let scale: CGFloat = isShort ? 0.66 : 1
        return Color.clear
            .frame(maxWidth: isShort ? 215 : .infinity).frame(height: 250 * scale)
            .overlay {
                GeometryReader { g in
                    picture
                        .frame(width: g.size.width / scale, height: 250)
                        .scaleEffect(scale, anchor: .topLeading)
                }
            }
            .background(Paper.wall.overlay(PaperFibre()))
            .clipShape(CutCard(corner: 14, seed: 6))
            .padding(9)
            .paperCard(corner: 20, seed: 7, lift: 1.4)
            .accessibilityElement()
            .accessibilityLabel("Marigold on a paper hill, with a few new blooms and a sprout nearby")
    }

    private var picture: some View {
        Color.clear
            .overlay(alignment: .bottom) {
                Image("hill_land_flowerbeds").resizable().scaledToFill()
                    .frame(width: 620, height: 368)
                    .offset(x: -70, y: 120)
            }
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    HillBlooms(species: .marigold, blooms: blooms, golden: 0)
                        .shadow(color: Paper.shade.opacity(0.3), radius: 5, x: 8, y: 6)
                    StoryActor(species: .marigold, mood: happy ? .delighted : .content, scale: 1)
                }
                .frame(width: 560, height: 400, alignment: .bottom)
                .scaleEffect(0.55, anchor: .bottom)
                .frame(width: 308, height: 220, alignment: .bottom)
                .offset(x: -24, y: -22)
            }
            .overlay(alignment: .bottomTrailing) {
                Image("hill_sprout").resizable().scaledToFit().frame(width: 52)
                    .shadow(color: Paper.shade.opacity(0.3), radius: 2, x: 3, y: 3)
                    .padding(.trailing, 28).padding(.bottom, 128)
            }
    }

    /// Two wins' worth, two blooms at a time.
    private func grow() async {
        if reduceMotion { blooms = 4; return }
        do {
            for _ in 0..<2 {
                try await Task.sleep(for: .seconds(1.1))
                happy = true
                withAnimation(.spring(response: 0.55, dampingFraction: 0.5)) { blooms += HillProgress.bloomsPerWin }
                try await Task.sleep(for: .seconds(1.3))
                happy = false
            }
        } catch { happy = false }
    }
}

#Preview {
    OnboardingView(onDismiss: {})
}
